package fr.entreprise.maintenance.features.assignments.api;

import java.math.BigDecimal;
import java.time.Instant;
import java.util.List;
import java.util.UUID;
import fr.entreprise.maintenance.features.assignments.domain.MissionApplication;
import fr.entreprise.maintenance.features.assignments.domain.MissionAssignment;
import fr.entreprise.maintenance.features.missions.publicapi.MissionReservations;
import fr.entreprise.maintenance.features.technicians.publicapi.TechnicianDirectory;
import fr.entreprise.maintenance.shared.idempotency.CommandReceipts;

/** DTO par acteur : l'ADMIN voit la fiche minimale du candidat ; le technicien ne voit que la projection publique de la mission. */
public final class AssignmentViews {
    private AssignmentViews() { }
    public record CommandView(UUID resourceId,long version,String state) { }
    public record CandidateView(UUID userId,String firstName,String lastName,String baseCity,List<String> declaredSkills) { }
    public record TermsView(long revision,String remuneration,String expenses,String currency,String taxBasis,String remunerationBasis,String expensesBasis) { }
    public record AdminApplicationView(UUID applicationId,CandidateView technician,MissionApplication.State state,long seenFinancialRevision,
            long version,Instant createdAt,Instant updatedAt) { }
    public record AdminApplicationPage(List<AdminApplicationView> items,long total,int page,int size) { }
    public record AdminAssignmentView(UUID assignmentId,UUID applicationId,CandidateView technician,MissionAssignment.State state,
            long selectedFinancialRevision,Instant reservedAt,Instant expiresAt,Instant decidedAt,TermsView acceptedTerms,
            String releaseReason,long version) { }
    public record AdminAssignmentPage(List<AdminAssignmentView> items,long total,int page,int size) { }
    public record MissionView(UUID missionId,String title,String publicSummary,List<String> skills,Instant windowStart,Instant windowEnd,
            String publicLatitude,String publicLongitude,String publicLabel,boolean published) { }
    public record OwnApplicationView(UUID applicationId,MissionApplication.State state,long seenFinancialRevision,Instant createdAt,Instant updatedAt,
            MissionView mission,TermsView currentTerms) { }
    public record OwnAssignmentView(UUID assignmentId,MissionAssignment.State state,Instant reservedAt,Instant expiresAt,Instant decidedAt,
            MissionView mission,TermsView currentTerms,TermsView acceptedTerms) { }
    public record OwnPage<T>(List<T> items,int page,int size) { }
    /** Mission de rattachement d'une candidature à examiner : de quoi ouvrir la mission dans le backoffice, sans montant ni adresse. */
    public record PendingMissionView(UUID missionId,UUID accountId,UUID siteId,String title,String publicLabel,Instant windowStart,Instant windowEnd,
            long financialRevision) { }
    public record PendingApplicationView(UUID applicationId,CandidateView technician,long seenFinancialRevision,Instant createdAt,PendingMissionView mission) { }
    public record PendingApplicationPage(List<PendingApplicationView> items,long total,boolean truncated) { }

    static CommandView command(CommandReceipts.ResourceResult r) { return new CommandView(r.resourceId(),r.version(),r.state()); }
    static CandidateView candidate(TechnicianDirectory.Candidate c,UUID user) {
        return c==null?new CandidateView(user,null,null,null,List.of())
                :new CandidateView(c.userId(),c.firstName(),c.lastName(),c.baseCity(),c.declaredSkills());
    }
    static TermsView terms(long revision,BigDecimal remuneration,BigDecimal expenses) {
        return new TermsView(revision,remuneration.toPlainString(),expenses==null?null:expenses.toPlainString(),"EUR","HT","FIXED","FIXED");
    }
    static TermsView terms(MissionReservations.Terms t) { return t==null?null:terms(t.revision(),t.remuneration(),t.expenses()); }
    static TermsView accepted(MissionAssignment a) {
        return a.acceptedFinancialRevision()==null?null:terms(a.acceptedFinancialRevision(),a.acceptedRemuneration(),a.acceptedExpenses());
    }
    static MissionView mission(MissionReservations.PublicMission m) {
        return m==null?null:new MissionView(m.missionId(),m.title(),m.publicSummary(),m.skills(),m.windowStart(),m.windowEnd(),
                m.publicLatitude().toPlainString(),m.publicLongitude().toPlainString(),m.publicLabel(),
                m.stage()==MissionReservations.Stage.PUBLISHED);
    }
}
