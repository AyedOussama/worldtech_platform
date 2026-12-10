package fr.entreprise.maintenance.features.assignments.domain;

import java.math.BigDecimal;
import java.time.Instant;
import java.util.List;
import java.util.Optional;
import java.util.UUID;

/** Persistance du module ; l'appelant a déjà verrouillé la mission (ordre : mission → affectation → candidature). */
public interface AssignmentStore {
    record Due(UUID assignmentId, UUID missionId) { }
    Optional<MissionApplication> lockApplicationOf(UUID missionId,UUID technician);
    MissionApplication lockApplication(UUID missionId,UUID applicationId);
    MissionApplication createApplication(UUID accountId,UUID missionId,UUID technician,long seenRevision,Instant now);
    MissionApplication changeApplication(MissionApplication current,MissionApplication.State target,long seenRevision,UUID actor,Instant now);
    int markOthersNotSelected(UUID missionId,UUID keptApplicationId,UUID actor,Instant now);
    Optional<MissionAssignment> lockActive(UUID missionId);
    Optional<UUID> missionOf(UUID assignmentId);
    MissionAssignment lockAssignment(UUID assignmentId);
    MissionAssignment createAssignment(MissionApplication application,long selectedRevision,UUID selectedBy,Instant now,Instant expiresAt);
    MissionAssignment decide(MissionAssignment current,MissionAssignment.State target,Instant now);
    MissionAssignment confirm(MissionAssignment current,long revision,BigDecimal remuneration,BigDecimal expenses,Instant now);
    MissionAssignment release(MissionAssignment current,UUID actor,String reason,Instant now);
    List<MissionApplication> applications(UUID missionId,MissionApplication.State state,int offset,int size);
    long countApplications(UUID missionId,MissionApplication.State state);
    List<MissionAssignment> assignments(UUID missionId,int offset,int size);
    long countAssignments(UUID missionId);
    List<MissionApplication> technicianApplications(UUID technician,int offset,int size);
    /** Candidatures SUBMITTED toutes missions confondues, les plus récentes d'abord (file ADMIN). */
    List<MissionApplication> submittedApplications(int limit);
    List<MissionAssignment> technicianAssignments(UUID technician,int offset,int size);
    List<Due> due(Instant now,int limit);
}
