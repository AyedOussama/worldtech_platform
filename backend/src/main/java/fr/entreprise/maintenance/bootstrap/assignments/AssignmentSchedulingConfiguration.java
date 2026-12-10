package fr.entreprise.maintenance.bootstrap.assignments;

import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.context.annotation.Configuration;
import org.springframework.scheduling.annotation.EnableScheduling;

@Configuration(proxyBeanMethods = false)
@ConditionalOnProperty(name = "app.assignments.expiry-enabled", havingValue = "true")
@EnableScheduling
public class AssignmentSchedulingConfiguration {
}
