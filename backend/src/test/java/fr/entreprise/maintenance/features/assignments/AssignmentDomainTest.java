package fr.entreprise.maintenance.features.assignments;

import java.time.Duration;
import java.time.Instant;
import java.util.UUID;
import fr.entreprise.maintenance.features.assignments.domain.AssignmentFailure;
import fr.entreprise.maintenance.features.assignments.domain.AssignmentRules;
import fr.entreprise.maintenance.features.assignments.domain.MissionApplication;
import fr.entreprise.maintenance.features.assignments.domain.MissionAssignment;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.params.ParameterizedTest;
import org.junit.jupiter.params.provider.EnumSource;
import org.junit.jupiter.params.provider.ValueSource;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

class AssignmentDomainTest {
    private static final Instant NOW=Instant.parse("2026-12-09T10:00:00Z");

    @Test void theConfirmationDelayDefaultsToADayAndStaysWithinOneToSeventyTwoHours() {
        assertThat(AssignmentRules.confirmationDelay(null)).isEqualTo(Duration.ofHours(24));
        assertThat(AssignmentRules.confirmationDelay(1)).isEqualTo(Duration.ofHours(1));
        assertThat(AssignmentRules.confirmationDelay(72)).isEqualTo(Duration.ofHours(72));
    }

    @ParameterizedTest @ValueSource(ints={Integer.MIN_VALUE,-1,0,73,Integer.MAX_VALUE})
    void anOutOfRangeDelayIsRefused(int hours) {
        assertThatThrownBy(()->AssignmentRules.confirmationDelay(hours)).isInstanceOfSatisfying(AssignmentFailure.class,
                f->assertThat(f.code()).isEqualTo(AssignmentFailure.Code.INVALID_ASSIGNMENT_INPUT));
    }

    @Test void theReservationNeverOutlivesTheStartOfTheIntervention() {
        var day=Duration.ofHours(24);
        assertThat(AssignmentRules.expiry(NOW,day,NOW.plus(Duration.ofDays(3)))).isEqualTo(NOW.plus(day));
        assertThat(AssignmentRules.expiry(NOW,day,NOW.plus(Duration.ofHours(6)))).isEqualTo(NOW.plus(Duration.ofHours(6)));
        assertThat(AssignmentRules.expiry(NOW,day,NOW.plus(day))).isEqualTo(NOW.plus(day));
    }

    @Test void aWindowAlreadyStartedLeavesNothingToReserve() {
        assertThatThrownBy(()->AssignmentRules.expiry(NOW,Duration.ofHours(1),NOW)).isInstanceOfSatisfying(AssignmentFailure.class,
                f->assertThat(f.code()).isEqualTo(AssignmentFailure.Code.ASSIGNMENT_STATE_CONFLICT));
        assertThatThrownBy(()->AssignmentRules.expiry(NOW,Duration.ofHours(1),NOW.minusSeconds(1))).isInstanceOf(AssignmentFailure.class);
        assertThatThrownBy(()->AssignmentRules.expiry(null,Duration.ofHours(1),NOW)).isInstanceOf(AssignmentFailure.class);
    }

    @Test void aReleaseReasonIsMandatoryBoundedAndFreeOfControlCharacters() {
        assertThat(AssignmentRules.reason("  Technicien indisponible\n(arrêt maladie)  ")).isEqualTo("Technicien indisponible\n(arrêt maladie)");
        assertThat(AssignmentRules.reason("x".repeat(2000))).hasSize(2000);
        for(String refused: new String[]{null,"","   ","x".repeat(2001),"motif\u0000caché","motif\u001b[31m"}) {
            assertThatThrownBy(()->AssignmentRules.reason(refused)).isInstanceOf(AssignmentFailure.class);
        }
    }

    @Test void revisionsAndPagesAreValidated() {
        assertThat(AssignmentRules.revision(0L)).isZero();
        assertThatThrownBy(()->AssignmentRules.revision(null)).isInstanceOf(AssignmentFailure.class);
        assertThatThrownBy(()->AssignmentRules.revision(-1L)).isInstanceOf(AssignmentFailure.class);
        AssignmentRules.bounds(0,1); AssignmentRules.bounds(10000,100);
        assertThatThrownBy(()->AssignmentRules.bounds(-1,20)).isInstanceOf(AssignmentFailure.class);
        assertThatThrownBy(()->AssignmentRules.bounds(0,0)).isInstanceOf(AssignmentFailure.class);
        assertThatThrownBy(()->AssignmentRules.bounds(0,101)).isInstanceOf(AssignmentFailure.class);
    }

    @Test void aReservationIsDueFromItsDeadlineAndOnlyWhileReserved() {
        var reserved=assignment(MissionAssignment.State.RESERVED);
        assertThat(reserved.active()).isTrue();
        assertThat(reserved.due(NOW.plusSeconds(3599))).isFalse();
        assertThat(reserved.due(NOW.plusSeconds(3600))).as("l'échéance elle-même est échue").isTrue();
        var confirmed=assignment(MissionAssignment.State.CONFIRMED);
        assertThat(confirmed.active()).isTrue();
        assertThat(confirmed.due(NOW.plus(Duration.ofDays(30)))).as("une affectation confirmée n'expire jamais").isFalse();
    }

    @ParameterizedTest @EnumSource(value=MissionAssignment.State.class,names={"DECLINED","EXPIRED","RELEASED"})
    void aClosedAssignmentNoLongerHoldsTheMission(MissionAssignment.State state) {
        assertThat(assignment(state).active()).isFalse();
        assertThat(assignment(state).due(NOW.plus(Duration.ofDays(1)))).isFalse();
    }

    @Test void onlyAWithdrawnOrUnselectedApplicationCanBeSubmittedAgain() {
        assertThat(application(MissionApplication.State.WITHDRAWN).resubmittable()).isTrue();
        assertThat(application(MissionApplication.State.NOT_SELECTED).resubmittable()).isTrue();
        assertThat(application(MissionApplication.State.SUBMITTED).resubmittable()).isFalse();
        assertThat(application(MissionApplication.State.SELECTED).resubmittable()).isFalse();
    }

    @Test void recordsRefuseIncompleteDataAndNeverPrintTheirContent() {
        assertThatThrownBy(()->new MissionApplication(null,UUID.randomUUID(),UUID.randomUUID(),UUID.randomUUID(),
                MissionApplication.State.SUBMITTED,0,0,NOW,NOW)).isInstanceOf(AssignmentFailure.class);
        assertThatThrownBy(()->new MissionApplication(UUID.randomUUID(),UUID.randomUUID(),UUID.randomUUID(),UUID.randomUUID(),
                MissionApplication.State.SUBMITTED,-1,0,NOW,NOW)).isInstanceOf(AssignmentFailure.class);
        assertThat(assignment(MissionAssignment.State.RELEASED).toString()).isEqualTo("MissionAssignment[redacted]");
    }

    private static MissionAssignment assignment(MissionAssignment.State state) {
        return new MissionAssignment(UUID.randomUUID(),UUID.randomUUID(),UUID.randomUUID(),UUID.randomUUID(),UUID.randomUUID(),state,
                0,UUID.randomUUID(),NOW,NOW.plusSeconds(3600),state==MissionAssignment.State.RESERVED?null:NOW.plusSeconds(60),
                null,null,null,state==MissionAssignment.State.RELEASED?"motif":null,0);
    }
    private static MissionApplication application(MissionApplication.State state) {
        return new MissionApplication(UUID.randomUUID(),UUID.randomUUID(),UUID.randomUUID(),UUID.randomUUID(),state,0,0,NOW,NOW);
    }
}
