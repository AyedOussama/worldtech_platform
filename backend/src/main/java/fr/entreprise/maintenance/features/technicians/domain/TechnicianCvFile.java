package fr.entreprise.maintenance.features.technicians.domain;

public record TechnicianCvFile(TechnicianCv metadata, byte[] content) {
    public TechnicianCvFile {
        if (metadata == null || content == null) {
            throw new TechnicianFailure(TechnicianFailure.Code.TECHNICIAN_CV_NOT_FOUND);
        }
        content = content.clone();
    }

    @Override public byte[] content() { return content.clone(); }
    @Override public String toString() { return "TechnicianCvFile[redacted]"; }
}
