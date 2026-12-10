package fr.entreprise.maintenance.features.assignments;

import java.math.BigDecimal;
import java.net.CookieManager;
import java.net.CookiePolicy;
import java.net.URI;
import java.net.http.HttpClient;
import java.net.http.HttpRequest;
import java.net.http.HttpResponse;
import java.sql.SQLException;
import java.sql.Timestamp;
import java.time.Duration;
import java.time.Instant;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.UUID;
import java.util.concurrent.Callable;
import java.util.concurrent.CountDownLatch;
import java.util.concurrent.Executors;
import javax.crypto.spec.SecretKeySpec;
import com.eatthepath.otp.TimeBasedOneTimePasswordGenerator;
import fr.entreprise.maintenance.features.assignments.application.AssignmentExpiry;
import fr.entreprise.maintenance.features.identity.application.AdministratorBootstrapService;
import fr.entreprise.maintenance.features.identity.domain.OpaqueTokens;
import fr.entreprise.maintenance.features.identity.publicapi.AccountProvisioning;
import fr.entreprise.maintenance.testinfra.MutableClock;
import fr.entreprise.maintenance.testinfra.PostgisFixture;
import org.bouncycastle.util.encoders.Base32;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.test.context.TestConfiguration;
import org.springframework.boot.test.web.server.LocalServerPort;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Import;
import org.springframework.context.annotation.Primary;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.test.annotation.DirtiesContext;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.context.DynamicPropertyRegistry;
import org.springframework.test.context.DynamicPropertySource;
import org.testcontainers.containers.GenericContainer;
import org.testcontainers.junit.jupiter.Container;
import org.testcontainers.junit.jupiter.Testcontainers;
import tools.jackson.databind.JsonNode;
import tools.jackson.databind.json.JsonMapper;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

/** Lot 08 sur PostgreSQL/PostGIS réel : candidature, sélection, confirmation, refus, expiration, libération et concurrence. */
@SpringBootTest(webEnvironment=SpringBootTest.WebEnvironment.RANDOM_PORT)
@ActiveProfiles("test")
@Testcontainers
@Import(AssignmentsIT.TimeConfiguration.class)
@DirtiesContext(classMode=DirtiesContext.ClassMode.AFTER_CLASS)
class AssignmentsIT {
    @TestConfiguration(proxyBeanMethods=false) static class TimeConfiguration { @Bean @Primary MutableClock testClock() { return new MutableClock(); } }
    @Container static final GenericContainer<?> DATABASE=PostgisFixture.container();
    @DynamicPropertySource static void properties(DynamicPropertyRegistry r) { PostgisFixture.properties(r,DATABASE); }
    @Autowired JdbcTemplate jdbc;
    @Autowired JsonMapper json;
    @Autowired MutableClock clock;
    @Autowired AdministratorBootstrapService bootstrap;
    @Autowired AccountProvisioning provision;
    @Autowired AssignmentExpiry expiry;
    @LocalServerPort int port;
    private String password,adminEmail,adminSecret;
    private UUID adminId,account,site;
    private Browser admin;

    @BeforeEach void setup() throws Exception {
        clock.reset(); jdbc.update("DELETE FROM app.auth_rate_bucket");
        // Isolation : la base est partagée entre tests ; une réservation laissée par un autre test ne doit pas fausser le décompte du job.
        jdbc.update("UPDATE app.mission_assignment SET state='EXPIRED',decided_at=expires_at,version=version+1 WHERE state='RESERVED'"); password=OpaqueTokens.generate()+" passphrase";
        adminEmail="assign-admin-"+UUID.randomUUID()+"@example.invalid"; adminId=bootstrap.create(adminEmail,password); verify(adminId);
        admin=login(adminEmail);
        var enrollment=body(admin.post("/api/web/v1/auth/mfa/enrollment/start",Map.of()),200);
        adminSecret=enrollment.get("secret").asText();
        body(admin.post("/api/web/v1/auth/mfa/enrollment/confirm",Map.of("enrollmentId",enrollment.get("enrollmentId").asText(),"code",otp())),200);
        var client=seedClient(); account=id(body(admin.post("/api/web/v1/admin/client-accounts",Map.of("dossierId",client)),201),"accountId");
        site=id(body(admin.post(adminAccount()+"/sites",Map.of("name","Site synthétique","address","Adresse privée synthétique","timeZone","Europe/Paris")),201),"siteId");
    }

    @Test void applicationSelectionAndConfirmationFreezeTheAcceptedTermsAndCloseTheMission() throws Exception {
        UUID mission=publishedMission(3600,"150.00","20.50");
        var a=technician("Alice"); var b=technician("Bruno");
        String key=key();
        var applied=body(a.post(apply(mission),Map.of("financialRevision",0),key),200);
        assertThat(body(a.post(apply(mission),Map.of("financialRevision",0),key),200)).isEqualTo(applied);
        assertThat(a.post(apply(mission),Map.of("financialRevision",0),key()).statusCode()).as("double candidature").isEqualTo(409);
        clock.advance(1); // horloge figée : ordre des candidatures déterministe
        body(b.post(apply(mission),Map.of("financialRevision",0),key()),200);
        var applications=admin.get(root(mission)+"/applications"); var list=body(applications,200);
        assertThat(list.get("total").asLong()).isEqualTo(2);
        assertThat(list.get("items").get(0).get("technician").get("firstName").asText()).isEqualTo("Alice");
        assertThat(applications.body()).doesNotContain("@example.invalid","+33");
        UUID applicationA=id(list.get("items").get(0),"applicationId");

        long version=missionVersion(mission);
        var selected=admin.send("POST",root(mission)+"/applications/"+applicationA+"/select",Map.of(),version,key(),true);
        var reservation=body(selected,200);
        assertThat(reservation.get("state").asText()).isEqualTo("RESERVED");
        assertThat(selected.headers().firstValue("ETag")).contains("\""+(version+1)+"\"");
        UUID assignment=id(reservation,"resourceId");
        assertThat(missionState(mission)).isEqualTo("AWAITING_CONFIRMATION");
        assertThat(body(a.get(nearby()),200).get("items").findValuesAsString("missionId")).as("une mission réservée quitte la découverte").doesNotContain(mission.toString());
        assertThat(technician("Chloé").post(apply(mission),Map.of("financialRevision",0),key()).statusCode()).isEqualTo(409);
        assertThat(b.post(confirm(assignment),Map.of("financialRevision",0),key()).statusCode()).as("affectation d'un autre").isEqualTo(404);

        var own=body(a.get("/api/mobile/v1/technician/assignments"),200).get("items").get(0);
        assertThat(own.get("state").asText()).isEqualTo("RESERVED");
        assertThat(own.get("currentTerms").get("remuneration").asText()).isEqualTo("150.00");
        assertThat(own.toString()).doesNotContain("Adresse privée","accountId","siteId");

        var confirmed=body(a.post(confirm(assignment),Map.of("financialRevision",0),key()),200);
        assertThat(confirmed.get("state").asText()).isEqualTo("CONFIRMED");
        assertThat(missionState(mission)).isEqualTo("PLANNED");
        var accepted=jdbc.queryForMap("SELECT accepted_financial_revision,accepted_remuneration,accepted_expenses,accepted_currency,accepted_tax_basis FROM app.mission_assignment WHERE assignment_id=?",assignment);
        assertThat(accepted.get("accepted_financial_revision")).isEqualTo(0L);
        assertThat((BigDecimal)accepted.get("accepted_remuneration")).isEqualByComparingTo("150.00");
        assertThat((BigDecimal)accepted.get("accepted_expenses")).isEqualByComparingTo("20.50");
        assertThat(accepted.get("accepted_currency")).isEqualTo("EUR");
        assertThat(applicationState(mission,b.user())).isEqualTo("NOT_SELECTED");
        assertThat(applicationState(mission,a.user())).isEqualTo("SELECTED");
        assertThat(admin.send("POST",root(mission)+"/financial-revisions",financial("190.00"),missionVersion(mission),key(),true).statusCode())
                .as("aucune révision après confirmation").isEqualTo(409);
        assertThat(jdbc.queryForObject("SELECT count(*) FROM app.business_event_outbox WHERE resource_id=? AND event_kind IN ('ASSIGNMENT_RESERVED','ASSIGNMENT_CONFIRMED')",Integer.class,assignment)).isEqualTo(2);
    }

    @Test void aRevisionDuringTheReservationRequiresConfirmingTheCurrentTerms() throws Exception {
        UUID mission=publishedMission(3600,"150.00",null);
        var a=technician("Alice"); body(a.post(apply(mission),Map.of("financialRevision",0),key()),200);
        assertThat(a.post(apply(mission),Map.of("financialRevision",3),key()).statusCode()).isEqualTo(409);
        UUID assignment=select(mission,a,null);
        body(admin.send("POST",root(mission)+"/financial-revisions",financial("175.00"),missionVersion(mission),key(),true),200);
        var stale=a.post(confirm(assignment),Map.of("financialRevision",0),key());
        assertThat(stale.statusCode()).isEqualTo(409); assertThat(body(stale,409).get("code").asText()).isEqualTo("ASSIGNMENT_TERMS_CHANGED");
        body(a.post(confirm(assignment),Map.of("financialRevision",1),key()),200);
        assertThat(jdbc.queryForObject("SELECT accepted_remuneration FROM app.mission_assignment WHERE assignment_id=?",BigDecimal.class,assignment)).isEqualByComparingTo("175.00");
    }

    @Test void anExpiredReservationCannotBeConfirmedAndReopensTheMissionForAnotherCandidate() throws Exception {
        UUID mission=publishedMission(6*3600,"150.00",null);
        var a=technician("Alice"); var b=technician("Bruno");
        body(a.post(apply(mission),Map.of("financialRevision",0),key()),200); body(b.post(apply(mission),Map.of("financialRevision",0),key()),200);
        UUID assignment=select(mission,a,1);
        Instant expires=jdbc.queryForObject("SELECT expires_at FROM app.mission_assignment WHERE assignment_id=?",Timestamp.class,assignment).toInstant();
        assertThat(Duration.between(clock.instant(),expires)).isBetween(Duration.ofHours(1).minusMillis(1),Duration.ofHours(1).plusMillis(1));
        clock.advance(3601);
        a=relogin(a);
        var late=a.post(confirm(assignment),Map.of("financialRevision",0),key());
        assertThat(body(late,409).get("code").asText()).isEqualTo("ASSIGNMENT_EXPIRED");
        assertThat(expiry.expireDue()).isEqualTo(1);
        assertThat(expiry.expireDue()).as("idempotent").isZero();
        assertThat(jdbc.queryForObject("SELECT state FROM app.mission_assignment WHERE assignment_id=?",String.class,assignment)).isEqualTo("EXPIRED");
        assertThat(missionState(mission)).isEqualTo("PUBLISHED");
        assertThat(applicationState(mission,a.user())).isEqualTo("NOT_SELECTED");
        assertThat(applicationState(mission,b.user())).isEqualTo("SUBMITTED");
        admin=adminLogin();
        UUID second=select(mission,b,null);
        Instant bounded=jdbc.queryForObject("SELECT expires_at FROM app.mission_assignment WHERE assignment_id=?",Timestamp.class,second).toInstant();
        Instant windowStart=jdbc.queryForObject("SELECT window_start FROM app.mission WHERE mission_id=?",Timestamp.class,mission).toInstant();
        assertThat(bounded).as("24 h demandées, bornées au début de la fenêtre").isEqualTo(windowStart);
    }

    @Test void aReservationLapsingAfterTheWindowStartLeavesTheMissionExpired() throws Exception {
        UUID mission=publishedMission(1800,"150.00",null);
        var a=technician("Alice"); body(a.post(apply(mission),Map.of("financialRevision",0),key()),200);
        select(mission,a,null);
        clock.advance(1801);
        assertThat(expiry.expireDue()).isEqualTo(1);
        assertThat(missionState(mission)).isEqualTo("EXPIRED");
        assertThat(jdbc.queryForObject("SELECT count(*) FROM app.business_event_outbox WHERE resource_id=? AND event_kind='MISSION_EXPIRED'",Integer.class,mission)).isEqualTo(1);
    }

    @Test void declineWithdrawAndAdministrativeReleaseReopenTheMission() throws Exception {
        UUID mission=publishedMission(6*3600,"150.00",null);
        var a=technician("Alice"); var b=technician("Bruno");
        body(a.post(apply(mission),Map.of("financialRevision",0),key()),200); body(b.post(apply(mission),Map.of("financialRevision",0),key()),200);
        body(b.post(withdraw(mission),Map.of(),key()),200);
        assertThat(applicationState(mission,b.user())).isEqualTo("WITHDRAWN");
        assertThat(b.post(withdraw(mission),Map.of(),key()).statusCode()).isEqualTo(409);
        body(b.post(apply(mission),Map.of("financialRevision",0),key()),200);
        assertThat(applicationState(mission,b.user())).as("une candidature retirée peut être soumise de nouveau").isEqualTo("SUBMITTED");

        UUID first=select(mission,a,null);
        assertThat(a.post(withdraw(mission),Map.of(),key()).statusCode()).as("une candidature sélectionnée se refuse").isEqualTo(409);
        body(a.post(decline(first),Map.of(),key()),200);
        assertThat(missionState(mission)).isEqualTo("PUBLISHED");

        clock.advance(1); // horloge figée : distingue les dates de réservation pour l'ordre de l'historique
        UUID second=select(mission,b,null);
        body(b.post(confirm(second),Map.of("financialRevision",0),key()),200);
        assertThat(admin.send("POST",root(mission)+"/assignments/"+second+"/release",Map.of("reason"," "),missionVersion(mission),key(),true).statusCode()).isEqualTo(400);
        var released=admin.send("POST",root(mission)+"/assignments/"+second+"/release",Map.of("reason","Technicien indisponible"),missionVersion(mission),key(),true);
        assertThat(body(released,200).get("state").asText()).isEqualTo("RELEASED");
        assertThat(missionState(mission)).isEqualTo("PUBLISHED");
        var history=body(admin.get(root(mission)+"/assignments"),200);
        assertThat(history.get("total").asLong()).isEqualTo(2);
        assertThat(history.get("items").get(0).get("releaseReason").asText()).isEqualTo("Technicien indisponible");
        assertThat(history.get("items").get(0).get("acceptedTerms").get("remuneration").asText()).isEqualTo("150.00");
        assertThat(history.get("items").get(1).get("state").asText()).isEqualTo("DECLINED");
    }

    @Test void twoConcurrentSelectionsReserveTheMissionOnlyOnce() throws Exception {
        UUID mission=publishedMission(6*3600,"150.00",null);
        var a=technician("Alice"); var b=technician("Bruno");
        UUID appA=id(body(a.post(apply(mission),Map.of("financialRevision",0),key()),200),"resourceId");
        UUID appB=id(body(b.post(apply(mission),Map.of("financialRevision",0),key()),200),"resourceId");
        long version=missionVersion(mission); String csrf=admin.csrf(); var start=new CountDownLatch(1);
        try(var pool=Executors.newFixedThreadPool(2)) {
            Callable<Integer> one=()->{ start.await(); return admin.sendWithCsrf("POST",root(mission)+"/applications/"+appA+"/select",Map.of(),version,key(),csrf).statusCode(); };
            Callable<Integer> two=()->{ start.await(); return admin.sendWithCsrf("POST",root(mission)+"/applications/"+appB+"/select",Map.of(),version,key(),csrf).statusCode(); };
            var first=pool.submit(one); var second=pool.submit(two); start.countDown();
            assertThat(List.of(first.get(),second.get())).containsExactlyInAnyOrder(200,412);
        }
        assertThat(jdbc.queryForObject("SELECT count(*) FROM app.mission_assignment WHERE mission_id=? AND state IN ('RESERVED','CONFIRMED')",Integer.class,mission)).isEqualTo(1);
    }

    @Test void confirmationRacingTheExpiryJobNeverProducesTwoOutcomes() throws Exception {
        UUID mission=publishedMission(6*3600,"150.00",null);
        var a=technician("Alice"); body(a.post(apply(mission),Map.of("financialRevision",0),key()),200);
        UUID assignment=select(mission,a,1);
        clock.advance(3599); a=relogin(a); var tech=a; var start=new CountDownLatch(1);
        try(var pool=Executors.newFixedThreadPool(2)) {
            var confirmation=pool.submit(()->{ start.await(); return tech.post(confirm(assignment),Map.of("financialRevision",0),key()).statusCode(); });
            var job=pool.submit(()->{ start.await(); return expiry.expireDue(); });
            start.countDown();
            assertThat(confirmation.get()).isEqualTo(200); assertThat(job.get()).as("pas encore échue").isZero();
        }
        clock.advance(10);
        assertThat(expiry.expireDue()).as("une affectation confirmée n'expire jamais").isZero();
        assertThat(jdbc.queryForObject("SELECT state FROM app.mission_assignment WHERE assignment_id=?",String.class,assignment)).isEqualTo("CONFIRMED");
    }

    @Test void wrongActorsStatesAndChannelsAreRefusedWithoutSideEffects() throws Exception {
        UUID mission=publishedMission(6*3600,"150.00",null);
        var a=technician("Alice"); UUID application=id(body(a.post(apply(mission),Map.of("financialRevision",0),key()),200),"resourceId");
        long version=missionVersion(mission);
        String clientEmail="assign-client-"+UUID.randomUUID()+"@example.invalid"; UUID clientUser=provision.createPendingClient(clientEmail,password); verify(clientUser);
        jdbc.update("UPDATE app.app_user SET status='ACTIVE' WHERE user_id=?",clientUser);
        Browser preMfa=login(adminEmail); Browser client=login(clientEmail);
        for(Browser denied:List.of(preMfa,client)) {
            assertThat(denied.send("POST",root(mission)+"/applications/"+application+"/select",Map.of(),version,key(),true).statusCode()).isEqualTo(403);
            assertThat(denied.get(root(mission)+"/applications").statusCode()).isEqualTo(403);
        }
        assertThat(admin.send("POST",root(mission)+"/applications/"+application+"/select",Map.of("confirmationHours",73),version,key(),true).statusCode()).isEqualTo(400);
        assertThat(admin.send("POST",root(mission)+"/applications/"+application+"/select",Map.of("confirmationHours",0),version,key(),true).statusCode()).isEqualTo(400);
        assertThat(admin.send("POST",root(mission)+"/applications/"+application+"/select",Map.of(),version+5,key(),true).statusCode()).isEqualTo(412);
        assertThat(admin.send("POST",root(mission)+"/applications/"+UUID.randomUUID()+"/select",Map.of(),version,key(),true).statusCode()).isEqualTo(404);
        jdbc.update("UPDATE app.app_user SET status='SUSPENDED' WHERE user_id=?",a.user());
        var suspended=admin.send("POST",root(mission)+"/applications/"+application+"/select",Map.of(),version,key(),true);
        assertThat(body(suspended,409).get("code").asText()).isEqualTo("TECHNICIAN_NOT_ELIGIBLE");
        assertThat(a.post(withdraw(mission),Map.of(),key()).statusCode()).isIn(401,403);
        assertThat(missionState(mission)).isEqualTo("PUBLISHED");
        assertThat(jdbc.queryForObject("SELECT count(*) FROM app.mission_assignment WHERE mission_id=?",Integer.class,mission)).isZero();

        UUID draft=id(body(admin.send("POST",missions(),missionBody(3600),null,key(),true),201),"resourceId");
        var c=technician("Chloé");
        assertThat(c.post(apply(draft),Map.of("financialRevision",0),key()).statusCode()).as("un brouillon n'existe pas").isEqualTo(404);
        assertThat(c.post(apply(UUID.randomUUID()),Map.of("financialRevision",0),key()).statusCode()).isEqualTo(404);
        assertThat(c.post(apply(mission),Map.of(),key()).statusCode()).isEqualTo(400);
        assertThat(new Mobile(UUID.randomUUID(),null).post(apply(mission),Map.of("financialRevision",0),key()).statusCode()).isEqualTo(401);
        String pendingEmail="assign-pending-"+UUID.randomUUID()+"@example.invalid"; UUID pending=provision.createPendingTechnician(pendingEmail,password); verify(pending);
        assertThat(new Mobile(pending,mobileLogin(pendingEmail)).post(apply(mission),Map.of("financialRevision",0),key()).statusCode()).isEqualTo(403);
    }

    @Test void theAdministratorQueueListsOnlyApplicationsAwaitingADecision() throws Exception {
        UUID open=publishedMission(6*3600,"150.00",null);
        UUID reserved=publishedMission(6*3600,"150.00",null);
        var a=technician("Alice"); var b=technician("Bruno");
        body(a.post(apply(open),Map.of("financialRevision",0),key()),200);
        body(a.post(apply(reserved),Map.of("financialRevision",0),key()),200);
        clock.advance(1); // horloge figée : la plus récente doit sortir en premier
        body(b.post(apply(open),Map.of("financialRevision",0),key()),200);
        body(b.post(apply(reserved),Map.of("financialRevision",0),key()),200);
        select(reserved,a,null); // la candidature de Bruno reste SUBMITTED mais n'appelle plus de décision

        var response=admin.get("/api/web/v1/admin/mission-applications/pending?size=100");
        var queue=body(response,200);
        var mine=new java.util.ArrayList<JsonNode>();
        queue.get("items").forEach(item->{ String m=item.get("mission").get("missionId").asText(); if(m.equals(open.toString())||m.equals(reserved.toString())) { mine.add(item); } });
        assertThat(mine).as("seule la mission encore attribuable figure dans la file").hasSize(2)
                .allSatisfy(item->assertThat(item.get("mission").get("missionId").asText()).isEqualTo(open.toString()));
        assertThat(mine.get(0).get("technician").get("firstName").asText()).isEqualTo("Bruno");
        assertThat(mine.get(1).get("technician").get("firstName").asText()).isEqualTo("Alice");
        var mission=mine.get(0).get("mission");
        assertThat(mission.get("accountId").asText()).isEqualTo(account.toString());
        assertThat(mission.get("siteId").asText()).isEqualTo(site.toString());
        assertThat(queue.get("total").asLong()).isGreaterThanOrEqualTo(2);
        assertThat(queue.get("truncated").asBoolean()).isFalse();
        assertThat(response.body()).doesNotContain("@example.invalid","+33","150.00","Adresse privée");

        body(b.post(withdraw(open),Map.of(),key()),200);
        var after=body(admin.get("/api/web/v1/admin/mission-applications/pending?size=100"),200);
        assertThat(after.get("items").findValuesAsString("applicationId")).as("un retrait sort de la file")
                .doesNotContain(mine.get(0).get("applicationId").asText()).contains(mine.get(1).get("applicationId").asText());

        String clientEmail="assign-client-"+UUID.randomUUID()+"@example.invalid"; UUID clientUser=provision.createPendingClient(clientEmail,password); verify(clientUser);
        jdbc.update("UPDATE app.app_user SET status='ACTIVE' WHERE user_id=?",clientUser);
        for(Browser denied:List.of(login(adminEmail),login(clientEmail))) {
            assertThat(denied.get("/api/web/v1/admin/mission-applications/pending").statusCode()).as("MFA récente et rôle ADMIN requis").isEqualTo(403);
        }
        assertThat(admin.get("/api/web/v1/admin/mission-applications/pending?size=0").statusCode()).isEqualTo(400);
        assertThat(admin.get("/api/web/v1/admin/mission-applications/pending?size=101").statusCode()).isEqualTo(400);
    }

    @Test void postgresKeepsOneActiveAssignmentAndImmutableRuntimePrivileges() throws Exception {
        UUID mission=publishedMission(6*3600,"150.00",null);
        var a=technician("Alice"); var b=technician("Bruno");
        body(a.post(apply(mission),Map.of("financialRevision",0),key()),200);
        UUID appB=id(body(b.post(apply(mission),Map.of("financialRevision",0),key()),200),"resourceId");
        select(mission,a,null);
        assertThatThrownBy(()->jdbc.update("INSERT INTO app.mission_assignment(assignment_id,account_id,mission_id,application_id,technician_user_id,state,"
                        +"selected_financial_revision,selected_by,reserved_at,expires_at) VALUES (?,?,?,?,?,'RESERVED',0,?,now(),now()+interval '1 hour')",
                UUID.randomUUID(),account,mission,appB,b.user(),adminId)).isInstanceOf(org.springframework.dao.DuplicateKeyException.class);
        for(String sql:List.of("DELETE FROM app.mission_assignment","DELETE FROM app.mission_application","UPDATE app.mission_assignment SET technician_user_id=selected_by",
                "UPDATE app.mission_assignment SET expires_at=now()","UPDATE app.mission_application SET technician_user_id=technician_user_id","DELETE FROM app.mission_application_history")) {
            try(var c=PostgisFixture.runtime(DATABASE);var st=c.createStatement()) {
                assertThatThrownBy(()->st.execute(sql)).as(sql).isInstanceOf(SQLException.class).satisfies(f->assertThat(((SQLException)f).getSQLState()).isEqualTo("42501"));
            }
        }
    }

    // ---- Aides ----

    private UUID publishedMission(long startsInSeconds,String remuneration,String expenses) throws Exception {
        UUID mission=id(body(admin.send("POST",missions(),missionBody(startsInSeconds),null,key(),true),201),"resourceId");
        var terms=new LinkedHashMap<String,Object>(); terms.put("remuneration",remuneration); terms.put("expenses",expenses); terms.put("reason","Motif interne");
        body(admin.send("POST",root(mission)+"/publish",terms,0L,key(),true),200);
        return mission;
    }
    private UUID select(UUID mission,Mobile technician,Integer hours) throws Exception {
        UUID application=jdbc.queryForObject("SELECT application_id FROM app.mission_application WHERE mission_id=? AND technician_user_id=?",UUID.class,mission,technician.user());
        var input=new LinkedHashMap<String,Object>(); input.put("confirmationHours",hours);
        return id(body(admin.send("POST",root(mission)+"/applications/"+application+"/select",input,missionVersion(mission),key(),true),200),"resourceId");
    }
    private long missionVersion(UUID mission) throws Exception {
        var response=admin.get(root(mission)); body(response,200);
        String tag=response.headers().firstValue("ETag").orElseThrow(); return Long.parseLong(tag.replace("\"",""));
    }
    private String missionState(UUID mission) { return jdbc.queryForObject("SELECT state FROM app.mission WHERE mission_id=?",String.class,mission); }
    private String applicationState(UUID mission,UUID technician) {
        return jdbc.queryForObject("SELECT state FROM app.mission_application WHERE mission_id=? AND technician_user_id=?",String.class,mission,technician);
    }
    private LinkedHashMap<String,Object> missionBody(long startsInSeconds) {
        var input=new LinkedHashMap<String,Object>(); input.put("title","Maintenance réseau"); input.put("publicSummary","Résumé public synthétique");
        input.put("skills",List.of("Réseau")); input.put("windowStart",clock.instant().plusSeconds(startsInSeconds).toString());
        input.put("windowEnd",clock.instant().plusSeconds(startsInSeconds+3600).toString()); input.put("publicLatitude",new BigDecimal("48.8566"));
        input.put("publicLongitude",new BigDecimal("2.3522")); input.put("publicLabel","Paris"); return input;
    }
    private Map<String,Object> financial(String remuneration) { var input=new LinkedHashMap<String,Object>(); input.put("remuneration",remuneration); input.put("expenses",null); input.put("reason","Révision"); return input; }
    private Mobile technician(String firstName) throws Exception {
        String email="assign-tech-"+UUID.randomUUID()+"@example.invalid";
        UUID user=provision.createPendingTechnician(email,password); verify(user);
        jdbc.update("UPDATE app.app_user SET status='ACTIVE' WHERE user_id=?",user);
        jdbc.update("INSERT INTO app.technician_onboarding(dossier_id,user_id,state,first_name,last_name,phone,base_city,radius_km,declared_skills,created_at,updated_at) "
                +"VALUES (?,?,'APPROVED',?,'Synthétique','+33 100000000','Paris',50,ARRAY['Réseau']::varchar[],now(),now())",UUID.randomUUID(),user,firstName);
        return new Mobile(user,mobileLogin(email),email);
    }
    private Mobile relogin(Mobile technician) throws Exception { return new Mobile(technician.user(),mobileLogin(technician.email()),technician.email()); }
    private UUID seedClient() throws Exception {
        String email="assign-client-"+UUID.randomUUID()+"@example.invalid"; UUID user=provision.createPendingClient(email,password); verify(user);
        jdbc.update("UPDATE app.app_user SET status='ACTIVE' WHERE user_id=?",user);
        UUID invitation=UUID.randomUUID(),dossier=UUID.randomUUID(); Timestamp now=Timestamp.from(clock.instant());
        jdbc.update("INSERT INTO app.client_invitation(invitation_id,email_normalized,email_display,invited_by,last_sent_by,accepted_user_id,created_at,expires_at,accepted_at) VALUES (?,?,?,?,?,?,?,?,?)",invitation,email,email,adminId,adminId,user,now,Timestamp.from(clock.instant().plusSeconds(172800)),now);
        jdbc.update("INSERT INTO app.client_onboarding(dossier_id,user_id,invitation_id,state,account_type,first_name,last_name,phone,address,organization_name,created_at,updated_at) VALUES (?,?,?,'APPROVED','BUSINESS','Client','Synthétique','+33 100000000','Adresse synthétique','Organisation synthétique',?,?)",dossier,user,invitation,now,now);
        return dossier;
    }
    private String otp() throws Exception {
        return new TimeBasedOneTimePasswordGenerator(Duration.ofSeconds(30),6,"HmacSHA1")
                .generateOneTimePasswordString(new SecretKeySpec(Base32.decode(adminSecret),"HmacSHA1"),clock.instant(),Locale.ROOT);
    }
    /** Après un saut d'horloge : nouvelle session primaire puis preuve MFA récente. */
    private Browser adminLogin() throws Exception {
        Browser browser=login(adminEmail); body(browser.post("/api/web/v1/auth/mfa/challenge",Map.of("code",otp())),204); return browser;
    }
    private void verify(UUID user) { jdbc.update("UPDATE app.local_credential SET email_verified_at=? WHERE user_id=?",Timestamp.from(clock.instant()),user); }
    private String adminAccount() { return "/api/web/v1/admin/client-accounts/"+account; }
    private String missions() { return adminAccount()+"/sites/"+site+"/missions"; }
    private String root(UUID mission) { return missions()+"/"+mission; }
    private static String apply(UUID mission) { return "/api/mobile/v1/technician/missions/"+mission+"/applications"; }
    private static String withdraw(UUID mission) { return apply(mission)+"/withdraw"; }
    private static String confirm(UUID assignment) { return "/api/mobile/v1/technician/assignments/"+assignment+"/confirm"; }
    private static String decline(UUID assignment) { return "/api/mobile/v1/technician/assignments/"+assignment+"/decline"; }
    private static String nearby() { return "/api/mobile/v1/technician/missions/nearby?latitude=48.8566&longitude=2.3522&radiusKm=50"; }
    private static String key() { return UUID.randomUUID().toString(); }
    private static UUID id(JsonNode node,String field) { return UUID.fromString(node.get(field).asText()); }
    private JsonNode body(HttpResponse<String> response,int expected) {
        assertThat(response.statusCode()).as(response.body()).isEqualTo(expected);
        return json.readTree(response.body().isEmpty()?"null":response.body());
    }
    private String mobileLogin(String email) throws Exception {
        var request=HttpRequest.newBuilder(URI.create(base("/api/mobile/v1/auth/login"))).header("Content-Type","application/json")
                .POST(HttpRequest.BodyPublishers.ofString(json.writeValueAsString(Map.of("email",email,"password",password)))).build();
        return body(HttpClient.newHttpClient().send(request,HttpResponse.BodyHandlers.ofString()),200).get("accessToken").asText();
    }
    private String base(String path) { return "http://127.0.0.1:"+port+path; }
    private Browser login(String email) throws Exception { Browser browser=new Browser(); body(browser.post("/api/web/v1/auth/login",Map.of("email",email,"password",password)),200); return browser; }

    /** Client MOBILE par jeton opaque ; aucun cookie ni CSRF. */
    private final class Mobile {
        private final UUID user; private final String token; private final String email;
        Mobile(UUID user,String token) { this(user,token,null); }
        Mobile(UUID user,String token,String email) { this.user=user; this.token=token; this.email=email; }
        UUID user() { return user; }
        String email() { return email; }
        HttpResponse<String> post(String path,Object input,String key) throws Exception { return send("POST",path,input,key); }
        HttpResponse<String> get(String path) throws Exception { return send("GET",path,null,null); }
        private HttpResponse<String> send(String method,String path,Object input,String key) throws Exception {
            var request=HttpRequest.newBuilder(URI.create(base(path))).header("Content-Type","application/json");
            if(token!=null) { request.header("Authorization","Bearer "+token); }
            if(key!=null) { request.header("Idempotency-Key",key); }
            var body=input==null?HttpRequest.BodyPublishers.noBody():HttpRequest.BodyPublishers.ofString(json.writeValueAsString(input));
            return HttpClient.newHttpClient().send(request.method(method,body).build(),HttpResponse.BodyHandlers.ofString());
        }
    }

    private final class Browser {
        final HttpClient http=HttpClient.newBuilder().cookieHandler(new CookieManager(null,CookiePolicy.ACCEPT_ALL)).build();
        HttpResponse<String> get(String path) throws Exception { return http.send(HttpRequest.newBuilder(URI.create(base(path))).GET().build(),HttpResponse.BodyHandlers.ofString()); }
        String csrf() throws Exception { return body(get("/api/web/v1/auth/csrf"),200).get("token").asText(); }
        HttpResponse<String> post(String path,Object input) throws Exception { return send("POST",path,input,null,key(),true); }
        HttpResponse<String> send(String method,String path,Object input,Long version,String key,boolean csrf) throws Exception { return sendWithCsrf(method,path,input,version,key,csrf?csrf():null); }
        HttpResponse<String> sendWithCsrf(String method,String path,Object input,Long version,String key,String csrf) throws Exception {
            var request=HttpRequest.newBuilder(URI.create(base(path))).header("Content-Type","application/json");
            if(version!=null) { request.header("If-Match","\""+version+"\""); } if(key!=null) { request.header("Idempotency-Key",key); } if(csrf!=null) { request.header("X-CSRF-TOKEN",csrf); }
            return http.send(request.method(method,HttpRequest.BodyPublishers.ofString(json.writeValueAsString(input))).build(),HttpResponse.BodyHandlers.ofString());
        }
    }
}
