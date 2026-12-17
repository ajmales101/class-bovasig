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
import java.text.DecimalFormat;
import java.util.HashMap;
import java.util.Map;
import java.util.Properties;

//IN CUSTUTILDAT ACCOUNT_NUMBER E MAI MIC, CAND COMPARA COMPARA CU SUBSTRING TABELUL CUSTUTILDAT COLOANA ACCOUNT NUMBER
public class COR83_UTILITY_PAYMENTS {

    public static final String sPathDev = "select pr_valoare2_EN from bv_parametrii where pr_nume='OUTPUT_DIR_UTIL' and pr_valoare1_en='dev'";
    public static final String sPathUat = "select pr_valoare2_EN from bv_parametrii where pr_nume='OUTPUT_DIR_UTIL' and pr_valoare1_en='uat'";
    public static final String sPathProd = "select pr_valoare2_EN from bv_parametrii where pr_nume='OUTPUT_DIR_UTIL' and pr_valoare1_en='prod'";

    //file name pt fisiere din custutil data, daca numele sau e in custutil dat ii pune numele ala
    public static final String SELECT_FILENAME = "select ACCOUNT_NUMBER, FILENAME from CUSTUTILDAT";
    public static final String SELECT_AMOUNT_PLUS = "select to_char(sum(to_number(nvl(amount,0),'99999999999999999.99')),'99999999999999999.99') as SUMA from stg_utility_transactions where account_number = ? and drcr_ind='+'";
    public static final String SELECT_AMOUNT_MINUS = "select to_char(sum(to_number(nvl(amount,0),'99999999999999999.99')),'99999999999999999.99') as SUMA from stg_utility_transactions where account_number = ? and drcr_ind='-'";
    public static final String SELECT_TRANS_PLUS ="select to_char(count(drcr_ind)) trans from STG_UTILITY_TRANSACTIONS where account_number = ? and drcr_ind='+'";
    public static final String SELECT_TRANS_MINUS="select to_char(count(drcr_ind)) trans from STG_UTILITY_TRANSACTIONS where account_number = ? and drcr_ind='-'";
    public static final String SELECT_QUERY_HEADER ="select account_number, ac_desc from STG_UTILITY_HEADER";
    public static final String SELECT_QUERY_DATA ="select RPAD(UTILITY_PAYMENT_FIELDS ,121,' ')||LPAD(trim(amount),13,'0')\r\n" +
            "||RPAD(DRCR_IND,1,' ')\r\n" +
            "||LPAD(TRN_REF,24,'0')||'*' RAND,\r\n" +
            "amount\r\n" +
            "from STG_UTILITY_TRANSACTIONS t\r\n" +
            "where account_number=?\r\n" +
            "order by account_number,trn_ref";

    public static DecimalFormat df = new DecimalFormat("#.00");
    private static String newLine = "\r\n";
    private  static final int pr_type=11;
    //todo de adaugat verificare daca exista procesul


    public static void main(String[] args) {

        //Logging
        String line="";
        String datacurenta= REPORT_UTILS.formatdata();
        PrintWriter pwLog=null;
        String filePath="";
        String pnumelog="";
        String bovasigHome="";

        //Database
        Statement stmt=null;
        PreparedStatement pstm=null;
        ResultSet rs=null;
        OracleCallableStatement pstmt=null;
        Connection connection = null;
        Properties properties=null;//properietati conexiune

        Process p=null;//todo procesul care ruleaza
        String runType="";//TEST SAU GSIT
        long processId=-1;


        PreparedStatement psmtAPlus=null;
        PreparedStatement psmtAMinus=null;
        ResultSet rsAPlus = null;
        ResultSet rsAMinus = null;
        PreparedStatement psmtTransPlus =null;
        PreparedStatement psmtTransMinus =null;
        ResultSet rsTransPlus=null;
        ResultSet rsTransMinus=null;


        //bovasig home
        /*bovasigHome=System.getenv("HOME");
        if(bovasigHome==null){
            System.out.println("ENVIROMENT VARIABLE HOME NOT PRESENT!");
            return;
        }*/
        //preluare argument

        //todo processId dat => apelat de process handler
        pnumelog="/u01/file_exchange/bovasig/UTILITIES/LOGS/COR83_"+ REPORT_UTILS.currentDateLogName()+".log";
        if(args.length>=1){
            runType=args[0];//todo GSIT SAU TEST
            if(runType.equals("GSIT")){
                //todo path de pe productie
                pnumelog="/u01/file_exchange/bovasig/UTILITIES/LOGS/COR83_"+ REPORT_UTILS.currentDateLogName()+".log";
            }
        }
        else{
            System.out.println("NOT ENOUGHT INPUT ARGUMENTS");
            return;
        }
        if(args.length>=2){//optional id (ramane -1 , sau ce e dat )
            if(args[1]!=null){
                try {
                    processId = Long.parseLong(args[1]);
                    System.out.println("STARTED RUNNING COR 83 UTILITY PROCESS:"+processId);//daca nu il da, rulat manual => pun functii de luat aici

                }catch(Exception e){
                    System.out.println("NO PROCESS ID GIVEN TO COR 83 UTILITY");
                }
            }
        }
        else{
            System.out.println("NO PROCESS ID GIVEN TO COR 83 UTILITY");
        }

        try {
            line="Info: "+"COR 83 Utility Payments started:"+" "+datacurenta+newLine;
            FileWriter fwLog=new FileWriter(pnumelog);
            pwLog=new PrintWriter(fwLog);
            pwLog.write(line);
            pwLog.flush();
        } catch (IOException e) {
            System.out.println("COULD NOT CREATE LOG FILE");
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
            p=REPORT_UTILS.getProcessToRun(connection,pr_type,processId);//todo processID e -1 sau dat, daca e -1, ia ultimul proces cu status 2, else ia fix procesu ala
            if (p == null) {//procese cu status 2
                throw new Exception("There are no processes to run right now");
            }
            //todo ia ultimul process de rulat(TOCMAIN CEL INTRODUS DE PROCEDURA CARE RULEAZA LA EOD)
            //sau din interfata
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
            //todo apelare pachet
            try {
                String querry = "begin ? := UTILITY_REP_PKG.insert_utility_COR83(?); end;";
                pstmt=null;
                pstmt = (OracleCallableStatement) connection.prepareCall(querry);
                pstmt.registerOutParameter(1, OracleTypes.VARCHAR);
                pstmt.setNUMBER(2,new NUMBER(p.getId()));
                pstmt.executeUpdate();

                String peroare = pstmt.getString(1);
                if (peroare != null && peroare.compareTo("OK") != 0) {
                    // connection.rollback();//se face in pachet
                    datacurenta= REPORT_UTILS.formatdata();
                    pwLog.write("Error: In  UTILITY_REP_PKG.insert_utility_COR83 :"+peroare+" "+datacurenta+newLine);
                    pwLog.flush();
                    pwLog.close();
                    REPORT_UTILS.cleanup(connection,stmt,rs,pstmt);
                    return;
                }
                else{
                    //todo Succes pachet 1
                    datacurenta= REPORT_UTILS.formatdata();
                    pwLog.write("Info: Succes UTILITY_REP_PKG.insert_utility_COR83"+" "+datacurenta+newLine);
                    pwLog.flush();
                    //commit se face in pachet
                }
                pstmt.close();
            }
            catch(Exception e){
                datacurenta= REPORT_UTILS.formatdata();
                pwLog.write("Error:  UTILITY_REP_PKG.insert_utility_COR83 "+" "+datacurenta+newLine);
                pwLog.write(REPORT_UTILS.getCustomStackTrace(e));
                pwLog.flush();
                pwLog.close();
                REPORT_UTILS.cleanup(connection,stmt,rs,pstmt);
                return;
            }
        }
        System.out.println(p.toString());
        REPORT_UTILS.updateProcessStatus(p.getId(),4,0,null,connection);
        //todo goleste director
        //todo incepe procesare
        filePath+=p.getBankDate()+"/";
        REPORT_UTILS.create_folder(filePath);
        System.out.println(filePath);
        try {
            REPORT_UTILS.golesteDirector(filePath,null);
        }catch(Exception e)
        {
            datacurenta= REPORT_UTILS.formatdata();
            pwLog.write("Error: Could not delete the content of: "+filePath+" "+datacurenta+newLine);
            pwLog.flush();
            //todo scrie eroarea in tabel
            if(connection!=null){
                String errMsg=e.getMessage();//sa ia si linia
                REPORT_UTILS.updateProcessStatus(p.getId(),10,1,errMsg,connection);
            }
            REPORT_UTILS.cleanup(connection,stmt,rs,pstmt);
            return;
        }

        datacurenta= REPORT_UTILS.formatdata();
        pwLog.write("Info: Content of: "+filePath+" was deleted "+datacurenta+newLine);
        pwLog.flush();

        //todo generare extrase
        try {
            //UTILITY HEADER
            stmt = connection.createStatement();
            rs = stmt.executeQuery(SELECT_QUERY_HEADER);
            Map<String,String> accounts = new HashMap<String,String>();
            datacurenta= REPORT_UTILS.formatdata();
            pwLog.write("Info: Reading STG_UTILITY_HEADER table "+datacurenta+newLine);
            pwLog.flush();

            while(rs.next()) {
                accounts.put(rs.getString("ACCOUNT_NUMBER"), rs.getString("AC_DESC"));
            }
            rs.close();
            stmt.close();

            //CUSTUTILDAT
            stmt=connection.createStatement();
            rs=stmt.executeQuery(SELECT_FILENAME);
            Map<String,String> accountsFileName = new HashMap<String,String>();
            datacurenta= REPORT_UTILS.formatdata();
            pwLog.write("Info: Reading CUSTUTILDAT table "+datacurenta+newLine);
            pwLog.flush();

            while(rs.next()) {
                accountsFileName.put(rs.getString("ACCOUNT_NUMBER"), rs.getString("FILENAME"));
            }
            rs.close();
            stmt.close();



            String sepMare = "";
            for(int i=1; i<=80;i++) {
                sepMare = sepMare+"*";
            }
            String sepMare2 = "";
            for(int i=1; i<=119;i++) {
                sepMare2 = sepMare2+"*";
            }

            datacurenta= REPORT_UTILS.formatdata();
            pwLog.write("Info: Generating dat files "+datacurenta+newLine);
            pwLog.flush();


            datacurenta= REPORT_UTILS.formatdata();
            pwLog.write("Info: Reading STG_UTILITY_TRANSACTIONS table "+datacurenta+newLine);
            pwLog.flush();

            psmtAPlus = connection.prepareStatement(SELECT_AMOUNT_PLUS);
            psmtAMinus = connection.prepareStatement(SELECT_AMOUNT_MINUS);
            psmtTransPlus = connection.prepareStatement(SELECT_TRANS_PLUS);
            psmtTransMinus = connection.prepareStatement(SELECT_TRANS_MINUS);
            pstm = connection.prepareStatement(SELECT_QUERY_DATA);
            pstm.setFetchSize(1000);

            int totalUtilityFiles = accounts.size();
            int completedUtilityFiles = 0;
            ProgressReporter.generationPhaseStart(totalUtilityFiles, filePath);
            for (Map.Entry<String, String> value : accounts.entrySet()) {
                rsAPlus = null;
                rsAMinus = null;
                rsTransPlus = null;
                rsTransMinus = null;

                pstm.setString(1, value.getKey());
                rs=pstm.executeQuery();
                String datFileName="";
                if(accountsFileName.containsKey(value.getKey().substring(0, 10))) {
                    datFileName = accountsFileName.get(value.getKey().substring(0, 10));
                }
                else {
                    datFileName = value.getKey().substring(0, 8) + "." + value.getKey().substring(8, 11);//todo substring nu e tot account name
                }
                psmtAPlus.setString(1,value.getKey());
                psmtAMinus.setString(1,value.getKey());
                rsAPlus = psmtAPlus.executeQuery();
                rsAMinus = psmtAMinus.executeQuery();
                psmtTransPlus.setString(1, value.getKey());
                psmtTransMinus.setString(1, value.getKey());
                rsTransPlus = psmtTransPlus.executeQuery();
                rsTransMinus = psmtTransMinus.executeQuery();
                File f=new File(filePath+datFileName.trim());
                ProgressReporter.generationFileStart(datFileName.trim(), filePath, value.getKey(), completedUtilityFiles, totalUtilityFiles);
                f.createNewFile();

                try (BufferedWriter fw = new BufferedWriter(new FileWriter(f), 65536)) {
                    if(value.getValue().length()<=59) {
                        fw.write("H" + value.getKey()+value.getValue() + ("                                                            ".substring(value.getValue().length()))+ /*REPORT_UTILS.codData()*/p.getBankDate()+ sepMare);//07012020
                    }
                    else {
                        fw.write("H" + value.getKey()+value.getValue()+ /*REPORT_UTILS.codData()*/p.getBankDate()+ sepMare);//07012020
                    }
                    fw.write("\r\n");

                    double totalAmountPlus = 0.00;
                    double totalAmountMinus = 0.00;
                    int nrTransPlus = 0;
                    int nrTransMinus = 0;

                    while(rs.next()) {
                        fw.write(rs.getString("RAND"));
                        fw.write("\r\n");
                    }
                    while(rsAPlus.next()) {
                        if(rsAPlus.getString("SUMA")!=null) {
                            totalAmountPlus = Double.parseDouble(rsAPlus.getString("SUMA"));
                        }
                    }
                    while(rsAMinus.next()) {
                        if(rsAMinus.getString("SUMA")!=null) {
                            totalAmountMinus = Double.parseDouble(rsAMinus.getString("SUMA"));
                        }
                    }
                    while(rsTransPlus.next()) {
                        if(rsTransPlus.getString("TRANS")!=null) {
                            nrTransPlus = Integer.parseInt(rsTransPlus.getString("TRANS"));
                        }
                    }
                    while(rsTransMinus.next()) {
                        if(rsTransMinus.getString("TRANS")!=null) {
                            nrTransMinus = Integer.parseInt(rsTransMinus.getString("TRANS"));
                        }
                    }
                    rsAPlus.close();
                    rsAMinus.close();
                    rsTransPlus.close();
                    rsTransMinus.close();
                    rs.close();

                    fw.write("T"+"000000".substring(Integer.toString(nrTransPlus).length()) + Integer.toString(nrTransPlus));
                    fw.write("00000000000000".substring(df.format(totalAmountPlus).length()) + df.format(totalAmountPlus));
                    fw.write("000000".substring(Integer.toString(nrTransMinus).length()) + Integer.toString(nrTransMinus));
                    fw.write("00000000000000".substring(df.format(totalAmountMinus).length()) + df.format(totalAmountMinus)+sepMare2);
                    fw.write("\r\n");
                }

                completedUtilityFiles++;
                ProgressReporter.generationFileDone(datFileName.trim(), filePath, value.getKey(), -1,
                        f.exists() ? f.length() : -1L, completedUtilityFiles, totalUtilityFiles);

                datacurenta= REPORT_UTILS.formatdata();
                pwLog.write("Info: File Created: "+datFileName+" "+datacurenta+newLine);
                pwLog.flush();

            }
            ProgressReporter.generationPhaseDone(completedUtilityFiles, totalUtilityFiles);
            pstm.close();
            psmtTransMinus.close();
            psmtTransPlus.close();
            psmtAPlus.close();
            psmtAMinus.close();
            REPORT_UTILS.updateProcessStatus(p.getId(), 10, 0,null, connection);//todo update process status, fara eroare
            REPORT_UTILS.cleanup(connection, stmt, rs, pstmt);//curata resurse
            pwLog.write("Done! "+ REPORT_UTILS.formatdata()+newLine);
            pwLog.flush();
            pwLog.close();
            System.out.println("Done!");
        }
        catch (Exception e) {
            if(connection!=null){
                String errMsg=e.getMessage();//sa ia si linia
                REPORT_UTILS.updateProcessStatus(p.getId(),10,1,errMsg,connection);
                REPORT_UTILS.cleanup(connection, stmt, rs, pstmt);
            }
            datacurenta= REPORT_UTILS.formatdata();
            pwLog.write("Error: "+datacurenta+newLine);
            pwLog.write(REPORT_UTILS.getCustomStackTrace(e));
            pwLog.flush();
            pwLog.close();
        }
        finally {
            try {
                if(rs != null) rs.close();
                if(pstm!=null)   pstm.close();
                if(stmt != null)  stmt.close();
                if(pstmt != null)  pstmt.close();
                if(rsAPlus != null)  rsAPlus.close();
                if(rsAMinus != null)  rsAMinus.close();
                if(psmtAPlus != null)  psmtAPlus.close();
                if(psmtAMinus != null)  psmtAMinus.close();
                if(rsTransPlus != null)  rsTransPlus.close();
                if(rsTransMinus != null)  rsTransMinus.close();
                if(psmtTransPlus != null)  psmtTransPlus.close();
                if(psmtTransMinus != null)  psmtTransMinus.close();
                if(connection!=null) connection.close();
            }
            catch (SQLException e){
                e.printStackTrace();
            }
        }
    }
}
