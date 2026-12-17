package CSVREPORTS;

import UTILS.Process;
import UTILS.ProgressReporter;
import UTILS.REPORT_UTILS;
import oracle.jdbc.OracleCallableStatement;
import oracle.jdbc.OracleTypes;
import oracle.sql.NUMBER;

import java.io.BufferedWriter;
import java.io.File;
import java.io.FileWriter;
import java.io.IOException;
import java.io.PrintWriter;
import java.sql.*;
import java.util.ArrayList;
import java.util.List;
import java.util.Properties;

public class COR93_FORWARD_COLLATERAL {

    public static final String malt = "select id_rpt_subm_ent1 from STG_FW_COLLAT where rownum=1";

    public static final String sPathDev = "select pr_valoare2_EN from bv_parametrii where pr_nume='OUTPUT_DIR_FW' and pr_valoare1_en='dev'";
    public static final String sPathUat = "select pr_valoare2_EN from bv_parametrii where pr_nume='OUTPUT_DIR_FW' and pr_valoare1_en='uat'";
    public static final String sPathProd = "select pr_valoare2_EN from bv_parametrii where pr_nume='OUTPUT_DIR_FW' and pr_valoare1_en='prod'";

    public static final String SELECT_QUERY = "SELECT message_ref,		\r\n" +
            "tr_typ,		\r\n" +
            "sequence_no,		\r\n" +
            "id_type_rptg_cpty1,		\r\n" +
            "id_rptg_cpty1,		\r\n" +
            "id_type_other_cpty1,		\r\n" +
            "id_othr_cpty1,	\r\n" +
            "id_type_rpt_subm_ent1,		\r\n" +
            "id_rpt_subm_ent1,		\r\n" +
            "collateral_portfolio_code_id1,		\r\n" +
            "collateral_date_id1,		\r\n" +
            "initial_margin_post_id1,	\r\n" +
            "ccy_initial_margin_post_id1,	\r\n" +
            "variation_margin_post_id1,	\r\n" +
            "ccy_variation_margin_post_id1,		\r\n" +
            "initial_margin_rec_id1,	\r\n" +
            "ccy_initial_margin_rec_id1,		\r\n" +
            "variation_margin_rec_id1,		\r\n" +
            "ccy_variation_margin_rec_id1,		\r\n" +
            "excess_collateral_post_id1,		\r\n" +
            "ccy_excess_collateral_post_id1,	\r\n" +
            "excess_collateral_rec_id1,	\r\n" +
            "ccy_excess_collateral_rec_id1,		\r\n" +
            "id_type_rptg_cpty2,		\r\n" +
            "id_rptg_cpty2,	\r\n" +
            "id_type_other_cpty2,	\r\n" +
            "id_other_cpty2,		\r\n" +
            "id_type_rpt_subn_ent2,		\r\n" +
            "id_rpt_subm_ent2,	\r\n" +
            "collateral_portfolio_code_id2,	\r\n" +
            "collateral_date_id2,	\r\n" +
            "initial_margin_post_id2,		\r\n" +
            "ccy_initial_margin_post_id2,		\r\n" +
            "variation_margin_post_id2,		\r\n" +
            "ccy_variation_margin_post_id2,	\r\n" +
            "initial_margin_rec_id2,	\r\n" +
            "ccy_initial_margin_rec_id2,	\r\n" +
            "variation_margin_rec_id2,	\r\n" +
            "ccy_variation_margin_rec_id2,		\r\n" +
            "excess_collateral_post_id2,		\r\n" +
            "ccy_excess_collateral_post_id2,	\r\n" +
            "excess_collateral_rec_id2,	\r\n" +
            "ccy_excess_collateral_rec_id2,	\r\n" +
            "trade_id,\r\n" +
            "action_type,\r\n" +
            "fwlevel FROM STG_FW_COLLAT";

    private static String newLine = "\r\n";
    private static final int pr_type = 9;

    public static void main(String[] args) {
        PrintWriter pwLog = null;
        String line = "";
        String datacurenta = REPORT_UTILS.formatdata();
        String filePath = "";
        String pnumelog="";
        String bovasigHome="";


        //Database
        Statement stmt = null;//folosite in cleanup
        ResultSet rs = null;
        Statement stmtMalt = null;
        ResultSet rsMalt = null;
        OracleCallableStatement pstmt = null;
        Connection connection = null;
        Properties properties=null;//properietati conexiune
        Process p=null;//todo procesul care ruleaza
        String runType="";//TEST SAU GSIT
        long processId=-1;//Dat din interfata dupa rulare pachet, sau daca nu e dat cauta unul(POATE A FOST RULAT LA EOD si nu are cum sa imi dea id)



        /*bovasigHome = System.getenv("HOME");
        if (bovasigHome == null) {
            System.out.println("ENVIROMENT VARIABLE HOME NOT PRESENT!");
            return;
        }*/
        pnumelog ="/u01/file_exchange/bovasig/FORWARD/LOGS/FORWARD_COLLATERAL_" + REPORT_UTILS.currentDateFileName() + ".log";

        if(args.length>=1){
            runType=args[0];//todo GSIT SAU TEST
            if(runType.equals("GSIT")){
                pnumelog = "/u01/file_exchange/bovasig/FORWARD/LOGS/FORWARD_COLLATERAL_" + REPORT_UTILS.currentDateFileName() + ".log";
            }
        }
        else{
            System.out.println("NOT ENOUGHT INPUT ARGUMENTS");
            return;
        }

        //todo processId dat => apelat de process handler
        if(args.length>=2){//optional id (ramane -1 , sau ce e dat )
            if(args[1]!=null){
                try {
                    processId = Long.parseLong(args[1]);
                    System.out.println("STARTED RUNNING FORWARD COLLATERAL PROCESS:" + processId);

                }catch(Exception e){
                    System.out.println("NO PROCESS ID GIVEN TO COR93_FORWARD_COLLATERAL");
                }
            }
        }
        else{
            System.out.println("NO PROCESS ID GIVEN TO COR93_FORWARD_COLLATERAL");
        }


        //todo log
        try {
            line = "Info: " + "Forward collateral started:" + " " + datacurenta + newLine;
            FileWriter fwLog = new FileWriter(pnumelog);
            pwLog = new PrintWriter(fwLog);
            pwLog.write(line);
            pwLog.flush();
        } catch (IOException e) {
            e.printStackTrace();
            return;
        }
//todo parsare xml
        datacurenta = REPORT_UTILS.formatdata();
        pwLog.write("Info: Parsing initaplicbovasig.xml " + " " + datacurenta + newLine);
        pwLog.flush();

        try {

            if (runType.equals("GSIT")) {
                properties = REPORT_UTILS.parseInitXml("../initaplicbovasig_gsit.xml");
            }
            else if(runType.equals("TEST")){
                properties = REPORT_UTILS.parseInitXml("../initaplicbovasig_test.xml");
            }
            else if(runType.equals("DEV")){
                properties = REPORT_UTILS.parseInitXml("../initaplicbovasig_dev.xml");
            }
        }
        catch(Exception e){
            datacurenta = REPORT_UTILS.formatdata();
            pwLog.write("Error: couldn't parse the initaplicbovasig.xml file " + datacurenta + newLine);
            pwLog.write(REPORT_UTILS.getCustomStackTrace(e));
            pwLog.flush();
            pwLog.close();
            return;
        }

        //todo database connection
        datacurenta = REPORT_UTILS.formatdata();
        pwLog.write("Info: Connecting to database " + " " + datacurenta + newLine);
        pwLog.flush();
        try {
            connection = REPORT_UTILS.getDatabaseConnection(properties.get("database").toString(),properties.get("username").toString(),properties.get("password").toString(), properties.get("ip").toString(), properties.get("port").toString());
        } catch (SQLException e) {
            datacurenta = REPORT_UTILS.formatdata();
            pwLog.write("Error: Connecting to Oracle database " + datacurenta + newLine);
            pwLog.write(REPORT_UTILS.getCustomStackTrace(e));
            pwLog.flush();
            pwLog.close();
            REPORT_UTILS.cleanup(connection, stmt, rs, pstmt);
            return;
        }
        //todo nu mai au rost system.out scrie in log acum
        datacurenta = REPORT_UTILS.formatdata();
        pwLog.write("Info: Getting File_Path " + " " + datacurenta + newLine);
        pwLog.flush();

        //todo get file path
        try{
            stmt = connection.createStatement();
            if (properties.get("systemtype").toString().equals("dev")) {
                rs = stmt.executeQuery(sPathDev);
            } else if (properties.get("systemtype").toString().equals("uat")) {
                rs = stmt.executeQuery(sPathUat);
            } else if (properties.get("systemtype").toString().equals("prod")) {
                rs = stmt.executeQuery(sPathProd);
            }
            filePath = "";
            while (rs.next()) {
                filePath = rs.getString(1);
            }
            stmt.close();
            rs.close();
        }catch (SQLException e){
            datacurenta = REPORT_UTILS.formatdata();
            pwLog.write("Error: Getting File_Path " + datacurenta + newLine);
            pwLog.write(REPORT_UTILS.getCustomStackTrace(e));
            pwLog.flush();
            pwLog.close();
            REPORT_UTILS.cleanup(connection, stmt, rs, pstmt);
            return;
        }

        try {
            p=REPORT_UTILS.getProcessToRun(connection,pr_type,processId);//todo processID e -1 sau dat, daca e -1, ia ultimul proces cu status 3, else ia fix procesu ala
            if (p == null) {
                throw new Exception("There are no processes to run right now");
            }
            //todo ia ultimul process de rulat(TOCMAIN CEL INTRODUS DE PROCEDURA CARE RULEAZA LA EOD)
        } catch (Exception e) {
            datacurenta = REPORT_UTILS.formatdata();
            pwLog.write("Error: "+datacurenta+newLine);
            pwLog.write(REPORT_UTILS.getCustomStackTrace(e));
            pwLog.flush();
            pwLog.close();
            REPORT_UTILS.cleanup(connection,stmt,rs,pstmt);
            return;
        }
        //### MANUAL
        if(p.getStatus().equals("1")){
            //todo incepe procesarea
            try {//todo FUNCTIE PACHET
                String querry = "begin ? := FW_CONTRACTS_PKG.FW_Collat(?); end;";//
                pstmt = (OracleCallableStatement) connection.prepareCall(querry);
                pstmt.registerOutParameter(1, OracleTypes.VARCHAR);
                pstmt.setNUMBER(2, new NUMBER(p.getId()));//ii da procesul
                pstmt.executeUpdate();

                String peroare = pstmt.getString(1);
                if (peroare != null && peroare.compareTo("OK") != 0) {
                    //connection.rollback();
                    datacurenta = REPORT_UTILS.formatdata();
                    pwLog.write("Error: In FW_CONTRACTS_PKG.FW_Collat:" + peroare + " " + datacurenta + newLine);
                    pwLog.flush();
                    pwLog.close();
                    REPORT_UTILS.cleanup(connection, stmt, rs, pstmt);
                    return;
                } else {
                    //todo Succes pachet
                    datacurenta = REPORT_UTILS.formatdata();
                    pwLog.write("Info: Executed FW_CONTRACTS_PKG.FW_Collat" + " " + datacurenta + newLine);
                    pwLog.flush();
                    //todo commit se face in pachet
                }
                pstmt.close();
            } catch (SQLException e) {
                datacurenta = REPORT_UTILS.formatdata();
                pwLog.write("Error: In FW_CONTRACTS_PKG.FW_Collat" + " " + datacurenta + newLine);
                pwLog.write(REPORT_UTILS.getCustomStackTrace(e));
                pwLog.flush();
                pwLog.close();
                REPORT_UTILS.cleanup(connection, stmt, rs, pstmt);//face status 3 si eroare pachetul daca da sql exception
                return;
            }
        }

        REPORT_UTILS.updateProcessStatus(p.getId(),4,0,null,connection);

        filePath+=p.getBankDate()+"/";
        REPORT_UTILS.create_folder(filePath);


        try {
            stmt = connection.createStatement();
            stmt.setFetchSize(1000);
            rs = stmt.executeQuery(SELECT_QUERY);
            datacurenta = REPORT_UTILS.formatdata();
            pwLog.write("Info:  Reading STG_FW_COLLAT table" + " " + datacurenta + newLine);
            pwLog.flush();

            ResultSetMetaData metadata = rs.getMetaData();
            int columnCount = metadata.getColumnCount();
            String tableHeader = "";
            List<String> tableRows = new ArrayList<String>();
            String sep = ";";


            datacurenta = REPORT_UTILS.formatdata();
            pwLog.write("Info: Generating table header for csv file" + " " + datacurenta + newLine);
            pwLog.flush();

            tableHeader = "MESSAGE-REF;TR-TYP;SEQUENCE-NO;ID-TYPE-RPTG-CPTY1;ID-RPTG-CPTY1;ID-TYPE-OTHER-CPTY1;ID-OTHER-CPTY1;ID-TYPE-RPT-SUBM-ENT1;ID-RPT-SUBM-ENT1;COLLATERAL-PORTFOLIO-CODE-ID1;COLLATERAL-DATE-ID1;INITIAL-MARGIN-POST-ID1;CCY-INITIAL-MARGIN-POST-ID1;VARIATION-MARGIN-POST-ID1;CCY-VARIATION-MARGIN-POST-ID1;INITIAL-MARGIN-REC-ID1;CCY-INITIAL-MARGIN-REC-ID1;VARIATION-MARGIN-REC-ID1;CCY-VARIATION-MARGIN-REC-ID1;EXCESS-COLLATERAL-POST-ID1;CCY-EXCESS-COLLATERAL-POST-ID1;EXCESS-COLLATERAL-REC-ID1;CCY-EXCESS-COLLATERAL-REC-ID1;ID-TYPE-RPTG-CPTY2;ID-RPTG-CPTY2;ID-TYPE-OTHER-CPTY2;ID-OTHER-CPTY2;ID-TYPE-RPT-SUBM-ENT2;ID-RPT-SUBM-ENT2;COLLATERAL-PORTFOLIO-CODE-ID2;COLLATERAL-DATE-ID2;INITIAL-MARGIN-POST-ID2;CCY-INITIAL-MARGIN-POST-ID2;VARIATION-MARGIN-POST-ID2;CCY-VARIATION-MARGIN-POST-ID2;INITIAL-MARGIN-REC-ID2;CCY-INITIAL-MARGIN-REC-ID2;VARIATION-MARGIN-REC-ID2;CCY-VARIATION-MARGIN-REC-ID2;EXCESS-COLLATERAL-POST-ID2;CCY-EXCESS-COLLATERAL-POST-ID2;EXCESS-COLLATERAL-REC-ID2;CCY-EXCESS-COLLATERAL-REC-ID2;TRADE-ID;ACTION-TYPE;LEVEL";

            datacurenta = REPORT_UTILS.formatdata();
            pwLog.write("Info: Generating table content for csv file" + " " + datacurenta + newLine);
            pwLog.flush();

            while (rs.next()) {
                StringBuilder row = new StringBuilder(512);
                for (int i = 1; i <= columnCount; i++) {
                    if (i > 1) row.append(sep);
                    String val = rs.getString(i);
                    if (val != null) {
                        row.append(val);
                    }
                }
                tableRows.add(row.toString());
            }

            //COD PT HEADER
            String codeMalt = "";

            stmtMalt = connection.createStatement();
            rsMalt = stmtMalt.executeQuery(malt);
            while (rsMalt.next()) {
                codeMalt = rsMalt.getString("id_rpt_subm_ent1");
            }
            rsMalt.close();
            stmtMalt.close();

            StringBuilder sepBuilder = new StringBuilder(45);
            for (int i = 1; i <= 45; i++) {
                sepBuilder.append(';');
            }
            String sepMare = sepBuilder.toString();

            //SCRIE IN CSV
            String csvFileName = REPORT_UTILS.currentDateFileName() + "BOVMCULIVE1.csv";
            File csvFile = new File(filePath + csvFileName);
            ProgressReporter.generationPhaseStart(1, filePath);
            ProgressReporter.generationFileStart(csvFileName, filePath, null, 0, 1);
            try (PrintWriter pw = new PrintWriter(new BufferedWriter(new FileWriter(csvFile), 65536))) {
                pw.write(codeMalt + sepMare);
                pw.write("\r\n");
                pw.write("RGTRESMMXXX" + sepMare);
                pw.write("\r\n");
                pw.write(REPORT_UTILS.currentDate() + sepMare);
                pw.write("\r\n");
                pw.write("R003" + sepMare);
                pw.write("\r\n");
                pw.write(tableHeader);
                pw.write("\r\n");

                for (String row : tableRows) {
                    pw.write(row);
                    pw.write("\r\n");
                }

                int trtypnr = tableRows.size() + 6;
                pw.write(trtypnr + sepMare);
            }

            ProgressReporter.generationFileDone(csvFileName, filePath, null, tableRows.size(),
                    csvFile.exists() ? csvFile.length() : -1L, 1, 1);
            ProgressReporter.generationPhaseDone(1, 1);
            datacurenta = REPORT_UTILS.formatdata();
            pwLog.write("Info: Csv file created" + filePath + REPORT_UTILS.currentDateFileName() + "BOVMCULIVE1.csv " + datacurenta + newLine);
            pwLog.flush();

            REPORT_UTILS.updateProcessStatus(p.getId(), 10, 0, null, connection);//todo update process status, fara eroare
            REPORT_UTILS.cleanup(connection, stmt, rs, pstmt);//curata resurse
            pwLog.write("Done! " + REPORT_UTILS.formatdata() + newLine);
            pwLog.flush();
            pwLog.close();
            System.out.println("Done!");

        } catch (Exception e) {

            if (connection != null) {
                String errMsg = e.getMessage();//sa ia si linia
                REPORT_UTILS.updateProcessStatus(p.getId(), 10, 1, errMsg, connection);
                REPORT_UTILS.cleanup(connection, stmt, rs, pstmt);
            }
            datacurenta = REPORT_UTILS.formatdata();
            pwLog.write("Error: Generating csv files!" + " " + datacurenta + newLine);
            pwLog.write(REPORT_UTILS.getCustomStackTrace(e));
            pwLog.flush();
            pwLog.close();
        } finally {
            if (rs != null) { try { rs.close(); } catch (SQLException ignored) {} }
            if (stmt != null) { try { stmt.close(); } catch (SQLException ignored) {} }
            if (pstmt != null) { try { pstmt.close(); } catch (SQLException ignored) {} }
            if (rsMalt != null) { try { rsMalt.close(); } catch (SQLException ignored) {} }
            if (stmtMalt != null) { try { stmtMalt.close(); } catch (SQLException ignored) {} }
            if (connection != null) { try { connection.close(); } catch (SQLException ignored) {} }
        }
    }
}

