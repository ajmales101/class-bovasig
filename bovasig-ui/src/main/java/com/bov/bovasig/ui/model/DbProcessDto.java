package com.bov.bovasig.ui.model;

public record DbProcessDto(
        long prId,
        int prType,
        String prTypeName,
        int prStatus,
        String prStatusLabel,
        String prBankDate,
        long prErrors,
        String prStarted,
        String prEnded,
        String prDateCreated,
        String prCreatedBy,
        String prContAdhoc,
        String prReason,
        String prBranch,
        String prRunType,
        String prEoyStartDt,
        String prEoyEndDt
) {
    public static String resolveTypeName(int type) {
        return switch (type) {
            case 1 -> "CASA Statements (XmlBOV)";
            case 3 -> "Loan Statements";
            case 4 -> "CORONA Files";
            case 5 -> "COR91 Forward Bank";
            case 6 -> "COR90 Forward Customer";
            case 7 -> "COR92 Forward MTM";
            case 8 -> "COR89 Forward New/Utilized";
            case 9 -> "COR93 Forward Collateral";
            case 10 -> "SOF / Fee Reports";
            case 11 -> "COR83 Utility Payments";
            case 12 -> "COR31 Audit SI Activity (DB-only)";
            case 13 -> "Audit Collection Schedule";
            case 14 -> "VAT Invoicing";
            case 20 -> "SOF / Fee Reports (EOY)";
            default -> "Process Type " + type;
        };
    }

    public static String resolveStatusLabel(int status) {
        return switch (status) {
            case 1 -> "Initiated";
            case 2 -> "DB Preparing";
            case 3 -> "Ready for Java";
            case 4 -> "Generating Files";
            case 10 -> "Finished";
            default -> "Status " + status;
        };
    }
}
