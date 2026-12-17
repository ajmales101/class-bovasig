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

public class COR92_FORWARD_MARKET_TO_MARKET {



    public static final String malt = "select id_rpt_subm_ent1 from STG_FW_MARKET_TO_MARKET where rownum=1";

    public static final String sPathDev = "select pr_valoare2_EN from bv_parametrii where pr_nume='OUTPUT_DIR_FW' and pr_valoare1_en='dev'";
    public static final String sPathUat = "select pr_valoare2_EN from bv_parametrii where pr_nume='OUTPUT_DIR_FW' and pr_valoare1_en='uat'";
    public static final String sPathProd = "select pr_valoare2_EN from bv_parametrii where pr_nume='OUTPUT_DIR_FW' and pr_valoare1_en='prod'";

    public static final String SELECT_QUERY = "SELECT MESSAGE_REF, \r\n" +
            "TR_TYP, \r\n" +
            "SEQUENCE_NO, \r\n" +
            "ID_TYPE_RPTG_CPTY1, \r\n" +
            "ID_RPTG_CPTY1, \r\n" +
            "ID_TYPE_OTHER_CPTY1, \r\n" +
            "ID_OTHER_CPTY1, \r\n" +
            "ID_TYPE_RPT_SUBM_ENT1, \r\n" +
            "ID_RPT_SUBM_ENT1, \r\n" +
            "trim(to_char(CONTRACT_VALUE_ID,'999999999999999.99')) CONTRACT_VALUE_ID, \r\n" +
            "CCY_VALUE_ID1, \r\n" +
            "VALUATION_TIMESTAMP_ID1, \r\n" +
            "VALUATION_TYPE_ID1, \r\n" +
            "ID_TYPE_RPTG_CPTY2, \r\n" +
            "ID_RPTG_CPTY2, \r\n" +
            "ID_TYPE_OTHER_CPTY2, \r\n" +
            "ID_OTHER_CPTY2, \r\n" +
            "ID_TYPE_RPT_SUBN_ENT2, \r\n" +
            "ID_RPT_RUBM_ENT2, \r\n" +
            "CONTRACT_VALUE_ID2, \r\n" +
            "CCY_VALUE_ID2, \r\n" +
            "VALUATION_TIMESTAMP_ID2, \r\n" +
            "VALUATION_TYPE_ID2, \r\n" +
            "TRADE_ID, \r\n" +
            "ACTION_TYPE, \r\n" +
            "FWLEVEL FROM STG_FW_MARKET_TO_MARKET";

    private static String newLine = "\r\n";
    private  static final int pr_type=7;

    public static void main(String[] args) {

        PrintWriter pwLog = null;
        String line="";
        String datacurenta= REPORT_UTILS.formatdata();
        String filePath="";
        String pnumelog="";
        String bovasigHome="";


        //Database
        Statement stmt=null;//folosite in cleanup
        ResultSet rs=null;
        Statement stmtMalt = null;
        ResultSet rsMalt = null;
        OracleCallableStatement pstmt=null;
        Connection connection = null;
        Properties properties=null;//properietati conexiune

        Process p=null;//todo procesul care ruleaza
        String runType="";//TEST SAU GSIT
        long processId=-1;//Dat din interfata dupa rulare pachet, sau daca nu e dat cauta unul(POATE A FOST RULAT LA EOD si nu are cum sa imi dea id)



        /*bovasigHome=System.getenv("HOME");
        if(bovasigHome==null){
            System.out.println("ENVIROMENT VARIABLE HOME NOT PRESENT!");
            return;
        }*/
        pnumelog="/u01/file_exchange/bovasig/FORWARD/LOGS/MARKET_TO_MARKET_"+ REPORT_UTILS.currentDateFileName()+".log";

        if(args.length>=1){
            runType=args[0];//todo GSIT SAU TEST
            if(runType.equals("GSIT")){
                pnumelog="/u01/file_exchange/bovasig/FORWARD/LOGS/MARKET_TO_MARKET_"+ REPORT_UTILS.currentDateFileName()+".log";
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
                    System.out.println("STARTED RUNNING FORWARD MARKET TO MARKET PROCESS:"+processId);

                }catch(Exception e){
                    System.out.println("NO PROCESS ID GIVEN TO COR92_MARKET_TO_MARKET");
                }
            }
        }
        else{
            System.out.println("NO PROCESS ID GIVEN TO COR92_MARKET_TO_MARKET");
        }
        try {
            line="Info: "+"Market to market started:"+" "+datacurenta+newLine;
            FileWriter fwLog=new FileWriter(pnumelog);
            pwLog=new PrintWriter(fwLog);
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
        if(p.getStatus().equals("1")){
            //todo incepe procesarea
            try {//todo FUNCTIE PACHET
                String querry = "begin ? := FW_CONTRACTS_PKG.FW_Contracts_MKtoMK(?); end;";//
                pstmt = (OracleCallableStatement) connection.prepareCall(querry);
                pstmt.registerOutParameter(1, OracleTypes.VARCHAR);
                pstmt.setNUMBER(2,new NUMBER(p.getId()));//ii da procesul
                pstmt.executeUpdate();

                String peroare = pstmt.getString(1);
                if (peroare != null && peroare.compareTo("OK") != 0) {
                    //connection.rollback();
                    datacurenta= REPORT_UTILS.formatdata();
                    pwLog.write("Error: In FW_CONTRACTS_PKG.FW_Contracts_MKtoMK:"+peroare+" "+datacurenta+newLine);
                    pwLog.flush();
                    pwLog.close();
                    REPORT_UTILS.cleanup(connection,stmt,rs,pstmt);
                    return;
                }
                else{
                    //todo Succes pachet
                    datacurenta= REPORT_UTILS.formatdata();
                    pwLog.write("Info: Executed FW_CONTRACTS_PKG.FW_Contracts_MKtoMK"+" "+datacurenta+newLine);
                    pwLog.flush();
                    //todo commit se face in pachet
                }
                pstmt.close();
            }catch(SQLException e) {
                datacurenta= REPORT_UTILS.formatdata();
                pwLog.write("Error: In FW_CONTRACTS_PKG.FW_Contracts_MKtoMK"+" "+datacurenta+newLine);
                pwLog.write(REPORT_UTILS.getCustomStackTrace(e));
                pwLog.flush();
                pwLog.close();
                REPORT_UTILS.cleanup(connection,stmt,rs,pstmt);
                return;
            }
        }

        REPORT_UTILS.updateProcessStatus(p.getId(),4,0,null,connection);

        filePath+=p.getBankDate()+"/";
        REPORT_UTILS.create_folder(filePath);


        //todo write data
        try{

            stmt = connection.createStatement();
            stmt.setFetchSize(1000);
            rs = stmt.executeQuery(SELECT_QUERY);
            datacurenta= REPORT_UTILS.formatdata();
            pwLog.write("Info:  Reading STG_FW_MARKET_TO_MARKET table"+" "+datacurenta+newLine);
            pwLog.flush();

            ResultSetMetaData metadata = rs.getMetaData();
            int columnCount = metadata.getColumnCount();
            String tableHeader = "";
            List<String> tableRows = new ArrayList<String>();
            String sep = ";";

            datacurenta= REPORT_UTILS.formatdata();
            pwLog.write("Info: Generating table header for csv file"+" "+datacurenta+newLine);
            pwLog.flush();

            tableHeader = "MESSAGE-REF;TR-TYP;SEQUENCE-NO;ID-TYPE-RPTG-CPTY1;ID-RPTG-CPTY1;ID-TYPE-OTHER-CPTY1;ID-OTHER-CPTY1;ID-TYPE-RPT-SUBM-ENT1;ID-RPT-SUBM-ENT1;CONTRACT-VALUE-ID1;CCY-VALUE-ID1;VALUATION-TIMESTAMP-ID1;VALUATION-TYPE-ID1;ID-TYPE-RPTG-CPTY2;ID-RPTG-CPTY2;ID-TYPE-OTHER-CPTY2;ID-OTHER-CPTY2;ID-TYPE-RPT-SUBM-ENT2;ID-RPT-SUBM-ENT2;CONTRACT-VALUE-ID2;CCY-VALUE-ID2;VALUATION-TIMESTAMP-ID2;VALUATION-TYPE-ID2;TRADE-ID;ACTION-TYPE;LEVEL";

            datacurenta= REPORT_UTILS.formatdata();
            pwLog.write("Info: Generating table content for csv file"+" "+datacurenta+newLine);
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

            stmtMalt=connection.createStatement();
            rsMalt=stmtMalt.executeQuery(malt);
            while (rsMalt.next()) {
                codeMalt = rsMalt.getString("id_rpt_subm_ent1");
            }
            rsMalt.close();
            stmtMalt.close();

            StringBuilder sepBuilder = new StringBuilder(25);
            for(int i=1;i<=25;i++) {
                sepBuilder.append(';');
            }
            String sepMare = sepBuilder.toString();

            //SCRIE IN CSV
            String csvFileName = REPORT_UTILS.currentDateFileName() + "BOVMVULIVE1.csv";
            File csvFile = new File(filePath + csvFileName);
            ProgressReporter.generationPhaseStart(1, filePath);
            ProgressReporter.generationFileStart(csvFileName, filePath, null, 0, 1);
            try (PrintWriter pw = new PrintWriter(new BufferedWriter(new FileWriter(csvFile), 65536))) {
                pw.write(codeMalt + sepMare);
                pw.write("\r\n");
                pw.write("RGTRESMMXXX"+sepMare);
                pw.write("\r\n");
                pw.write(REPORT_UTILS.currentDate() +sepMare);
                pw.write("\r\n");
                pw.write("R002" +sepMare);
                pw.write("\r\n");
                pw.write(tableHeader);
                pw.write("\r\n");

                for (String row : tableRows) {
                    pw.write(row);
                    pw.write("\r\n");
                }

                int trtypnr = tableRows.size()+6;
                pw.write(trtypnr + sepMare);
            }

            ProgressReporter.generationFileDone(csvFileName, filePath, null, tableRows.size(),
                    csvFile.exists() ? csvFile.length() : -1L, 1, 1);
            ProgressReporter.generationPhaseDone(1, 1);
            datacurenta= REPORT_UTILS.formatdata();
            pwLog.write("Info: Csv file created"+filePath+ REPORT_UTILS.currentDateFileName()+"BOVMVULIVE1.csv "+datacurenta+newLine);
            pwLog.flush();

            REPORT_UTILS.updateProcessStatus(p.getId(), 10, 0,null, connection);//todo update process status, fara eroare
            REPORT_UTILS.cleanup(connection,stmt,rs,pstmt);//curata resurse
            pwLog.write("Done! "+ REPORT_UTILS.formatdata()+newLine);
            pwLog.flush();
            pwLog.close();
            System.out.println("Done!");

        } catch (Exception e) {

            if(connection!=null){
                String errMsg=e.getMessage();//sa ia si linia
                REPORT_UTILS.updateProcessStatus(p.getId(),10,1,errMsg,connection);
                REPORT_UTILS.cleanup(connection, stmt, rs, pstmt);
            }
            datacurenta= REPORT_UTILS.formatdata();
            pwLog.write("Error: Generating csv files!"+" "+datacurenta+newLine);
            pwLog.write(REPORT_UTILS.getCustomStackTrace(e));
            pwLog.flush();
            pwLog.close();
        }
        finally {
            if(rs != null) { try { rs.close(); } catch (SQLException ignored) {} }
            if(stmt != null) { try { stmt.close(); } catch (SQLException ignored) {} }
            if(pstmt != null) { try { pstmt.close(); } catch (SQLException ignored) {} }
            if(rsMalt != null) { try { rsMalt.close(); } catch (SQLException ignored) {} }
            if(stmtMalt != null) { try { stmtMalt.close(); } catch (SQLException ignored) {} }
            if(connection!=null) { try { connection.close(); } catch (SQLException ignored) {} }
        }
    }
}
