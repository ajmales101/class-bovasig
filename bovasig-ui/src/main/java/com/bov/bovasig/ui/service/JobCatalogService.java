package com.bov.bovasig.ui.service;

import com.bov.bovasig.ui.model.JavaJobCatalogItemDto;
import org.springframework.stereotype.Service;

import java.util.List;
import java.util.Optional;

@Service
public class JobCatalogService {

    private final List<JavaJobCatalogItemDto> catalog = List.of(
            new JavaJobCatalogItemDto("eod-handler", "EOD Process Handler", "EOD_PROCESS_HANDLER", null,
                    "Orchestrator", "Polls BV_PROCESSES (PR_STATUS=3, PR_REASON='EOD') and executes all ready EOD jobs sequentially.",
                    false, List.of(), false, false, "Replaces EOD_Cron.sh when run on demand or via scheduler."),
            new JavaJobCatalogItemDto("xml-bov", "CASA Statements (XmlBOV)", "STATEMENTS.XmlBOV", 1,
                    "Statements", "Generates CASA & Term Deposit XML statements and invokes concatenateCasaStmt.sh in batch mode.",
                    true, List.of("batch", "adhoc"), true, false, "Batch mode expects concatenateCasaStmt.sh next to JAR."),
            new JavaJobCatalogItemDto("loan-statements", "Loan Statements", "STATEMENTS.LoanStatements", 3,
                    "Statements", "Generates Loan XML statements and packages batches.",
                    true, List.of("batch", "adhoc", "smeinvest", "regenerate"), true, false, "Supports batch, adhoc, smeinvest, and regenerate modes."),
            new JavaJobCatalogItemDto("bov-charges", "Statement Charges (BOV_charges)", "STATEMENTS.BOV_charges", null,
                    "Statements", "Calls CHARGES_PKG.charges_files and writes _HDR / _DTL / _CRC settlement files.",
                    false, List.of(), false, false, "Normally executed after CASA/Loan batch runs."),
            new JavaJobCatalogItemDto("fee-reports", "SOF / Fee Reports", "CSVREPORTS.FEE_REPORTS", 10,
                    "SOF & Fees", "Generates Statement of Fees XML reports for batch or adhoc requests.",
                    true, List.of("batch", "adhoc"), true, false, "Mapped to manualProcess.sh type 10."),
            new JavaJobCatalogItemDto("fee-reports-eoy", "SOF / Fee Reports (EOY)", "CSVREPORTS.FEE_REPORTS_EOY", 20,
                    "SOF & Fees", "End-of-Year Statement of Fees XML generator using SOF_INT_ALL_DR / CR.",
                    false, List.of(), true, true, "Defaults to high-memory JVM (-Xms1G -Xmx5G, like javarun3.sh)."),
            new JavaJobCatalogItemDto("corona-files", "CORONA Reconciliation Files", "CSVREPORTS.CORONA_FILES", 4,
                    "CSV Reports", "Generates CORONA statement files and transfers via FileTransfer.",
                    false, List.of(), true, false, "Mapped to manualProcess.sh type 4."),
            new JavaJobCatalogItemDto("cor83-utility", "COR83 Utility Payments", "CSVREPORTS.COR83_UTILITY_PAYMENTS", 11,
                    "CSV Reports", "Generates fixed-width utility payment files per utility company.",
                    false, List.of(), true, false, "Mapped to manualProcess.sh type 11."),
            new JavaJobCatalogItemDto("cor89-fw-new", "COR89 Forward New/Utilized", "CSVREPORTS.COR89_FORWARD_NEWUTILIZED", 8,
                    "Forwards", "Exports BOVMMXLIVE1.csv forward contracts report.",
                    false, List.of(), true, false, "Mapped to manualProcess.sh type 8."),
            new JavaJobCatalogItemDto("cor90-fw-cust", "COR90 Forward Customer", "CSVREPORTS.COR90_FORWARD_CUST", 6,
                    "Forwards", "Exports BOVMXTDELEGATELIVE1.csv customer forward contracts report.",
                    false, List.of(), true, false, "Mapped to manualProcess.sh type 6."),
            new JavaJobCatalogItemDto("cor91-fw-bank", "COR91 Forward Bank", "CSVREPORTS.COR91_FORWARD_BANK", 5,
                    "Forwards", "Exports BOVMXTLIVE1.csv bank forward contracts report.",
                    false, List.of(), true, false, "Mapped to manualProcess.sh type 5."),
            new JavaJobCatalogItemDto("cor92-fw-mtm", "COR92 Forward Market-to-Market", "CSVREPORTS.COR92_FORWARD_MARKET_TO_MARKET", 7,
                    "Forwards", "Exports BOVMVULIVE1.csv mark-to-market forward valuation report.",
                    false, List.of(), true, false, "Mapped to manualProcess.sh type 7."),
            new JavaJobCatalogItemDto("cor93-fw-collat", "COR93 Forward Collateral", "CSVREPORTS.COR93_FORWARD_COLLATERAL", 9,
                    "Forwards", "Exports BOVMCULIVE1.csv forward collateral report.",
                    false, List.of(), true, false, "Mapped to manualProcess.sh type 9."),
            new JavaJobCatalogItemDto("vat-invoicing", "VAT Invoicing", "CSVREPORTS.VAT_INVOICING", 14,
                    "VAT", "Generates VAT tax invoice and receipt XML statements.",
                    false, List.of(), true, false, "Process type 14.")
    );

    public List<JavaJobCatalogItemDto> getCatalog() {
        return catalog;
    }

    public Optional<JavaJobCatalogItemDto> findByKey(String key) {
        return catalog.stream().filter(c -> c.key().equals(key)).findFirst();
    }
}
