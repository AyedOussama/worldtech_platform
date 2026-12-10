package fr.entreprise.maintenance.features.technicians.infrastructure;

import java.util.Arrays;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import fr.entreprise.maintenance.features.technicians.publicapi.TechnicianDirectory;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.stereotype.Repository;
import org.springframework.transaction.annotation.Propagation;
import org.springframework.transaction.annotation.Transactional;

@Repository
@Transactional(propagation=Propagation.MANDATORY)
public class JdbcTechnicianDirectory implements TechnicianDirectory {
    private final JdbcTemplate jdbc;
    public JdbcTechnicianDirectory(JdbcTemplate jdbc) { this.jdbc=jdbc; }
    @Override public Map<UUID,Candidate> candidates(List<UUID> users) {
        var result=new LinkedHashMap<UUID,Candidate>();
        if(users.isEmpty()) { return result; }
        jdbc.query("SELECT user_id,first_name,last_name,base_city,declared_skills FROM app.technician_onboarding WHERE user_id=ANY(?::uuid[])",
                row -> {
                    var skills=row.getArray("declared_skills");
                    UUID user=row.getObject("user_id",UUID.class);
                    result.put(user,new Candidate(user,row.getString("first_name"),row.getString("last_name"),row.getString("base_city"),
                            skills==null?List.of():Arrays.stream((String[])skills.getArray()).toList()));
                },(Object)users.stream().map(UUID::toString).toArray(String[]::new));
        return result;
    }
}
