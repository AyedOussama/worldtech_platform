package fr.entreprise.maintenance.features.technicians.domain;

import java.security.MessageDigest;
import java.security.NoSuchAlgorithmException;
import java.time.Instant;
import java.util.HexFormat;
import java.util.Locale;

public record TechnicianCv(String fileName, long sizeBytes, String sha256, Instant uploadedAt) {
    public static final int MAX_BYTES = 5 * 1024 * 1024;

    public TechnicianCv {
        if (fileName == null || fileName.isBlank() || fileName.length() > 200
                || fileName.chars().anyMatch(Character::isISOControl)
                || !fileName.toLowerCase(Locale.ROOT).endsWith(".pdf")) {
            throw new TechnicianFailure(TechnicianFailure.Code.TECHNICIAN_CV_INVALID);
        }
        if (sizeBytes < 5 || sizeBytes > MAX_BYTES || sha256 == null || !sha256.matches("[0-9a-f]{64}") || uploadedAt == null) {
            throw new TechnicianFailure(TechnicianFailure.Code.TECHNICIAN_CV_INVALID);
        }
    }

    public static TechnicianCv inspect(byte[] content, String submittedName, Instant uploadedAt) {
        if (content != null && content.length > MAX_BYTES) {
            throw new TechnicianFailure(TechnicianFailure.Code.TECHNICIAN_CV_TOO_LARGE);
        }
        if (content == null || content.length < 5 || !startsWithPdf(content) || !endsWithPdfMarker(content)) {
            throw new TechnicianFailure(TechnicianFailure.Code.TECHNICIAN_CV_INVALID);
        }
        return new TechnicianCv(safeFileName(submittedName), content.length, sha256(content), uploadedAt);
    }

    private static boolean startsWithPdf(byte[] content) {
        byte[] prefix = {'%', 'P', 'D', 'F', '-'};
        if (content.length < prefix.length) return false;
        for (int index = 0; index < prefix.length; index++) {
            if (content[index] != prefix[index]) return false;
        }
        return true;
    }

    private static boolean endsWithPdfMarker(byte[] content) {
        byte[] marker = {'%', '%', 'E', 'O', 'F'};
        int from = Math.max(0, content.length - 2048);
        for (int index = from; index <= content.length - marker.length; index++) {
            boolean matches = true;
            for (int offset = 0; offset < marker.length; offset++) {
                if (content[index + offset] != marker[offset]) {
                    matches = false;
                    break;
                }
            }
            if (matches) return true;
        }
        return false;
    }

    private static String safeFileName(String value) {
        String name = value == null ? "" : value.strip();
        int separator = Math.max(name.lastIndexOf('/'), name.lastIndexOf('\\'));
        if (separator >= 0) name = name.substring(separator + 1);
        if (name.isBlank()) name = "cv.pdf";
        if (name.length() > 200 || name.chars().anyMatch(Character::isISOControl)) {
            throw new TechnicianFailure(TechnicianFailure.Code.TECHNICIAN_CV_INVALID);
        }
        if (!name.toLowerCase(Locale.ROOT).endsWith(".pdf")) {
            if (name.length() + 4 > 200) throw new TechnicianFailure(TechnicianFailure.Code.TECHNICIAN_CV_INVALID);
            name = name + ".pdf";
        }
        return name;
    }

    private static String sha256(byte[] content) {
        try {
            return HexFormat.of().formatHex(MessageDigest.getInstance("SHA-256").digest(content));
        } catch (NoSuchAlgorithmException failure) {
            throw new IllegalStateException(failure);
        }
    }

    @Override public String toString() { return "TechnicianCv[redacted]"; }
}
