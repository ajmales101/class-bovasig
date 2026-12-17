package STATEMENTS;

import java.io.*;
import java.nio.file.Files;
import java.nio.file.Path;
import java.nio.file.Paths;
import java.nio.file.StandardCopyOption;
import java.sql.*;
import java.text.DateFormat;
import java.text.SimpleDateFormat;
import java.util.*;
import java.util.Date;

import UTILS.ProgressReporter;
import UTILS.REPORT_UTILS;
import org.w3c.dom.Document;
import org.w3c.dom.NamedNodeMap;
import org.w3c.dom.Node;
import org.w3c.dom.NodeList;
import org.xml.sax.SAXException;
import oracle.jdbc.OracleCallableStatement;
import oracle.jdbc.OracleTypes;

import static UTILS.REPORT_UTILS.formatdata;
import static UTILS.REPORT_UTILS.getCustomStackTrace;

public class BOV_charges {


    public static final String sPathDev = "select pr_valoare2_EN,pr_valoare3_en from bv_parametrii where pr_nume='CHARGES' and pr_valoare1_en='dev'";
    public static final String sPathUat = "select pr_valoare2_EN,pr_valoare3_EN from bv_parametrii where pr_nume='CHARGES' and pr_valoare1_en='uat'";
    public static final String sPathProd = "select pr_valoare2_EN, pr_valoare3_EN from bv_parametrii where pr_nume='CHARGES' and pr_valoare1_en='prod'";

    private static String newLine = "\r\n";

    //public static String fileName_hdr="SettlementFile_HDR.txt";
    //public static String fileName_dtl="SettlementFile_DTL.txt";
    //public static String fileName_ctl="SettlementFile_CRC.txt";

    public static void main(String[] args)  {

        Connection connection;
        Properties properties=null;//properietati conexiune

        OracleCallableStatement opstmt=null;
        Statement stmt=null;
        PreparedStatement pstm=null;
        ResultSet rs=null;
        String filePath="";
        String destFilePath=null;


        PrintWriter pwLog=null;
        String datacurenta=REPORT_UTILS.formatdata();
        datacurenta=datacurenta.replaceAll(" ","_");
        datacurenta=datacurenta.replaceAll(":","");
        datacurenta=datacurenta.replaceAll("/","");
        String fileName_hdr="BOVASIG_"+datacurenta+"_HDR.txt"; //modificat 03.12.2019 --pentru CUAT-2777
        String fileName_dtl="BOVASIG_"+datacurenta+"_DTL.txt";
        String fileName_ctl="BOVASIG_"+datacurenta+"_CRC.txt";
        String line="";
        String bovasigHome="";
        String pnumelog="";//todo pt creare log
        String pproces=null;
        String enviroment="";//TEST SAU GSIT
        FileWriter fw=null;

       /* bovasigHome=System.getenv("HOME");
        if(bovasigHome==null){
            System.out.println("ENVIROMENT VARIABLE HOME NOT PRESENT!");
            return;
        }*/
        pnumelog = "/u01/file_exchange/bovasig/XmlOutput/LOGS/" + "Charges"+ REPORT_UTILS.currentDateLogName()+".log";
        if(args.length>=1) {

            enviroment=args[0];
            if(!enviroment.equals("GSIT") && !enviroment.equals("TEST") && !enviroment.equals("DEV")){
                System.out.println("Enviroment must be GSIT OR TEST");
                return;
            }
            if (enviroment.equals("GSIT")) {
                pnumelog = "/u01/file_exchange/bovasig/XmlOutput/LOGS/" + "Charges"+ REPORT_UTILS.currentDateLogName()+".log";
            }
        }
        else{
            System.out.println("NOT ENOUGHT INPUT ARGUMENTS");
            return;
        }
        //todo write log
        try {
            line = "Info: " + "Charges started:" + " " + datacurenta + newLine;
            FileWriter fwLog = new FileWriter(pnumelog);
            pwLog = new PrintWriter(fwLog);
            pwLog.write(line);
            pwLog.flush();
        } catch (IOException e) {
            e.printStackTrace();
            return;
        }

        //todo parsare xml
        datacurenta = formatdata();
        pwLog.write("Info: Parsing initaplicbovasig.xml " + " " + datacurenta + newLine);
        pwLog.flush();

        try {
            if (enviroment.equals("GSIT")) {
                properties = REPORT_UTILS.parseInitXml("../initaplicbovasig_gsit.xml");
            }
            else if(enviroment.equals("TEST")){
                properties = REPORT_UTILS.parseInitXml("../initaplicbovasig_test.xml");
            }
            else if(enviroment.equals("DEV")){
                properties = REPORT_UTILS.parseInitXml("../initaplicbovasig_dev.xml");
            }
        }
        catch(Exception e){
            datacurenta = formatdata();
            pwLog.write("Error: couldn't parse the initaplicbovasig.xml file " + datacurenta + newLine);
            pwLog.write(getCustomStackTrace(e));
            pwLog.flush();
            pwLog.close();
            return;
        }

        //todo database connection
        datacurenta = formatdata();
        pwLog.write("Info: Connecting to database " + " " + datacurenta + newLine);
        pwLog.flush();
        try {
            connection = REPORT_UTILS.getDatabaseConnection(properties.get("database").toString(),properties.get("username").toString(),properties.get("password").toString(), properties.get("ip").toString(), properties.get("port").toString());
        } catch (SQLException e) {
            datacurenta = formatdata();
            pwLog.write("Error: Connecting to Oracle database " + datacurenta + newLine);
            pwLog.write(getCustomStackTrace(e));
            pwLog.flush();
            pwLog.close();
            return;
        }
        datacurenta=formatdata();
        pwLog.write("Info: Connected to database "+" "+datacurenta+newLine);
        pwLog.flush();

        try{
            stmt = connection.createStatement();
            rs=null;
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
                destFilePath=rs.getString(2);
            }
            if(destFilePath==null)destFilePath="";
            rs.close();
            stmt.close();
        }catch (SQLException e){
            datacurenta = REPORT_UTILS.formatdata();
            pwLog.write("Error: Getting File_Path " + datacurenta + newLine);
            pwLog.write(getCustomStackTrace(e));
            pwLog.flush();
            pwLog.close();
            REPORT_UTILS.cleanup(connection, stmt, rs, opstmt);
            return;
        }
        if(!destFilePath.isEmpty() && !Files.exists(Paths.get(destFilePath) )){
            System.out.println("NU EXISTA DIRECTORUL:"+destFilePath);
            try {
                Files.createDirectories(Paths.get(destFilePath));
            } catch (IOException e) {
                e.printStackTrace();
            }
        }
        datacurenta=formatdata();
        line="Info: Call function charges_files "+datacurenta+newLine;
        pwLog.write(line);
        pwLog.flush();
        try{
            String pdata=null,pus="admin";//pproces="1183";
            String query2 = "begin ? := charges_pkg.charges_files(?,?); end;";
            opstmt =(OracleCallableStatement) connection.prepareCall(query2);
            opstmt.registerOutParameter(1,OracleTypes.VARCHAR);
            opstmt.registerOutParameter(2,OracleTypes.NUMERIC);
            opstmt.setNUMBER(2,null); //process //opstmt.setString(2,pproces); //process
            opstmt.setString(3,pus); //puser
            opstmt.executeUpdate();
            System.out.println("iau rsp:");
            String rsp1=opstmt.getString(1);
            System.out.println("afisez rsp:"+rsp1);
            opstmt.close();

            if("OK".equals(rsp1)){
                System.out.println("Data was entered in the tables _hdr, _dtl, _ctl");
                datacurenta=formatdata();
                line="Info: Data was entered in the tables. "+datacurenta+newLine;
                pwLog.write(line);
                pwLog.flush();
            }
            else{
                //Error
                System.out.println("Error, the function charges_files was not called "+rsp1);
                datacurenta=formatdata();
                line="Error: In charges_files "+rsp1+" "+datacurenta+newLine;
                pwLog.write(line);
                pwLog.flush();
                pwLog.close();
                REPORT_UTILS.cleanup(connection,null,null,opstmt);
                return;
            }
        }
        catch(Exception e){
            datacurenta=formatdata();
            line="Error: in function charges_files "+datacurenta+newLine;
            pwLog.write(line);
            pwLog.write(getCustomStackTrace(e));
            pwLog.flush();
            pwLog.close();
            REPORT_UTILS.cleanup(connection,stmt,rs,opstmt);
            return;
        }


        //create files _hdr, _dtl, _ctl
        ProgressReporter.generationPhaseStart(3, filePath);
        ProgressReporter.generationFileStart(fileName_hdr, filePath, null, 0, 3);
        datacurenta=formatdata();
        pwLog.write("Info: Create file: "+fileName_hdr+" "+datacurenta+newLine);
        pwLog.flush();

        File f=new File(filePath+fileName_hdr);

        if (f.exists() && !f.isDirectory()) {
            datacurenta=formatdata();
            pwLog.write("Info: File allready exists: "+fileName_hdr+" "+datacurenta+newLine);
            pwLog.flush();

            System.out.println("File allready exits: "+filePath+fileName_hdr);
        }
        else {
            try {
                f.createNewFile();
            } catch (IOException e) {
                e.printStackTrace();
            }
            datacurenta=formatdata();
            pwLog.write("Info: New file created: "+fileName_hdr+" "+datacurenta+newLine);
            pwLog.flush();

            try (BufferedWriter bw = new BufferedWriter(new FileWriter(f), 65536);
                 Statement hdrStmt = connection.createStatement();
                 ResultSet hdrRs = hdrStmt.executeQuery("select line from stg_charges_file_header")) {
                datacurenta=formatdata();
                pwLog.write("Info: Read info from HEADER "+datacurenta+newLine);
                pwLog.flush();

                while (hdrRs.next()) {
                    bw.write(hdrRs.getString("line")+System.lineSeparator());
                }
            }
            catch(Exception e) {
                datacurenta=formatdata();
                pwLog.write("Error: "+datacurenta+newLine);
                pwLog.write(getCustomStackTrace(e));
                pwLog.flush();
                pwLog.close();
                REPORT_UTILS.cleanup(connection,stmt,rs,opstmt);
                return;
            }

            File dest_hdr=new File(destFilePath+fileName_hdr);
            try {
                if(!destFilePath.isEmpty()) Files.copy(f.toPath(),dest_hdr.toPath(), StandardCopyOption.REPLACE_EXISTING);
            } catch (IOException e) {
                e.printStackTrace();
            }

        }

        //create file _dtl
        ProgressReporter.generationFileDone(fileName_hdr, filePath, null, -1, f.exists() ? f.length() : -1L, 1, 3);
        ProgressReporter.generationFileStart(fileName_dtl, filePath, null, 1, 3);
        datacurenta=formatdata();
        pwLog.write("Info: Create file: "+fileName_dtl+" "+datacurenta+newLine);
        pwLog.flush();

        File f2=new File(filePath+fileName_dtl);
        if (f2.exists() && !f2.isDirectory()) {
            datacurenta=formatdata();
            pwLog.write("Info: File allready exists: "+fileName_dtl+" "+datacurenta+newLine);
            pwLog.flush();
            System.out.println("File allready exits: "+filePath+fileName_dtl);
        }
        else {
            try {
                f2.createNewFile();
            } catch (IOException e) {
                e.printStackTrace();
            }
            datacurenta=formatdata();
            pwLog.write("Info: New file created: "+fileName_dtl+" "+datacurenta+newLine);
            pwLog.flush();
            try (BufferedWriter bw = new BufferedWriter(new FileWriter(f2), 65536);
                 Statement dtlStmt = connection.createStatement()) {
                dtlStmt.setFetchSize(1000);
                try (ResultSet dtlRs = dtlStmt.executeQuery("select line from stg_charges_file_dtl")) {
                    datacurenta=formatdata();
                    pwLog.write("Info: Read info from Detail "+datacurenta+newLine);
                    pwLog.flush();

                    while (dtlRs.next()) {
                        bw.write(dtlRs.getString("line")+System.lineSeparator());
                    }
                }
            }
            catch(Exception e) {
                datacurenta=formatdata();
                pwLog.write("Error: "+datacurenta+newLine);
                pwLog.write(getCustomStackTrace(e));
                pwLog.flush();
                pwLog.close();
                REPORT_UTILS.cleanup(connection,stmt,rs,opstmt);
                return;
            }

            File dest_dtl=new File(destFilePath+fileName_dtl);
            try {
                if(!destFilePath.isEmpty()) Files.copy(f2.toPath(),dest_dtl.toPath(), StandardCopyOption.REPLACE_EXISTING);
            } catch (IOException e) {
                e.printStackTrace();
            }
        }

        //create file _ctl
        ProgressReporter.generationFileDone(fileName_dtl, filePath, null, -1, f2.exists() ? f2.length() : -1L, 2, 3);
        ProgressReporter.generationFileStart(fileName_ctl, filePath, null, 2, 3);
        datacurenta=formatdata();
        pwLog.write("Info: Create file: "+fileName_ctl+" "+datacurenta+newLine);
        pwLog.flush();

        File f3=new File(filePath+fileName_ctl);
        if (f3.exists() && !f3.isDirectory()) {
            datacurenta=formatdata();
            pwLog.write("Info: File allready exists: "+fileName_ctl+" "+datacurenta+newLine);
            pwLog.flush();
            System.out.println("File allready exits: "+filePath+fileName_ctl);
        }
        else {
            try {
                f3.createNewFile();
            } catch (IOException e) {
                e.printStackTrace();
            }
            datacurenta=formatdata();
            pwLog.write("Info: New file created: "+fileName_ctl+" "+datacurenta+newLine);
            pwLog.flush();

            try (BufferedWriter bw = new BufferedWriter(new FileWriter(f3), 65536);
                 Statement ctlStmt = connection.createStatement();
                 ResultSet ctlRs = ctlStmt.executeQuery("select line from stg_charges_file_ctl")) {
                while (ctlRs.next()) {
                    bw.write(ctlRs.getString("line")+System.lineSeparator());
                }
            }
            catch(Exception e) {
                datacurenta=formatdata();
                pwLog.write("Error: "+datacurenta+newLine);
                pwLog.write(getCustomStackTrace(e));
                pwLog.flush();
                pwLog.close();
                REPORT_UTILS.cleanup(connection,stmt,rs,opstmt);
                return;
            }

            File dest_ctl=new File(destFilePath+fileName_ctl);
            try {
                if(!destFilePath.isEmpty()) Files.copy(f3.toPath(),dest_ctl.toPath(), StandardCopyOption.REPLACE_EXISTING);
            } catch (IOException e) {
                e.printStackTrace();
            }
        }

        ProgressReporter.generationFileDone(fileName_ctl, filePath, null, -1, f3.exists() ? f3.length() : -1L, 3, 3);
        ProgressReporter.generationPhaseDone(3, 3);
        ProgressReporter.finalizingPhase("Updating BV_STMT_CHARGES status");
        try (PreparedStatement updStmt = connection.prepareStatement("update BV_STMT_CHARGES t set chg_status='P' where t.chg_status = 'U'  ")) {
            datacurenta=formatdata();
            pwLog.write("Info: Update status in table BV_STMT_CHARGES "+datacurenta+newLine);
            pwLog.flush();
            updStmt.executeUpdate();
            connection.commit();
        }
        catch(SQLException e)
        {
            datacurenta=formatdata();
            line="SQL Error: "+datacurenta+newLine;
            pwLog.write(line);
            pwLog.write(getCustomStackTrace(e));
            pwLog.flush();
        }

        datacurenta=formatdata();
        pwLog.write("Info:"+" Done "+datacurenta+newLine);
        pwLog.flush();
        pwLog.close();
        REPORT_UTILS.cleanup(connection,stmt,rs,opstmt);
        //################## END

    }// main
}
