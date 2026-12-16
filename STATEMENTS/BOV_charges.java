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

import UTILS.REPORT_UTILS;
import com.sun.org.apache.xerces.internal.parsers.DOMParser;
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
            stmt.close();
            rs.close();
        }catch (SQLException e){
            datacurenta = REPORT_UTILS.formatdata();
            pwLog.write("Error: Getting File_Path " + datacurenta + newLine);
            pwLog.write(getCustomStackTrace(e));
            pwLog.flush();
            pwLog.close();
            return;
        }
        if(destFilePath!="" && !Files.exists(Paths.get(destFilePath) )){
            System.out.println("NU EXISTA DIRECTORUL:"+destFilePath.toString());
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

            if(rsp1.compareTo("OK")==0){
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
            return;
        }


        //create files _hdr, _dtl, _ctl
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

            try {
                fw=new FileWriter(f);

                datacurenta=formatdata();
                pwLog.write("Info: Read info from HEADER "+datacurenta+newLine);
                pwLog.flush();

                stmt=connection.createStatement();
                rs=stmt.executeQuery("select line from stg_charges_file_header");

                while (rs.next()) {
                    fw.write(rs.getString("line")+System.lineSeparator());
                    fw.flush();
                }
                fw.close();
                rs.close();
                stmt.close();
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
                if(destFilePath!="")Files.copy(f.toPath(),dest_hdr.toPath(), StandardCopyOption.REPLACE_EXISTING);
            } catch (IOException e) {
                e.printStackTrace();
            }

        }

        //create file _dtl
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
            try {
                fw=new FileWriter(f2);

                stmt=connection.createStatement();
                rs=stmt.executeQuery("select line from stg_charges_file_dtl");

                datacurenta=formatdata();
                pwLog.write("Info: Read info from Detail "+datacurenta+newLine);
                pwLog.flush();

                while (rs.next()) {
                    fw.write(rs.getString("line")+System.lineSeparator());
                    fw.flush();
                }
                fw.close();
                rs.close();
                stmt.close();
            }
            catch(Exception e) {
                datacurenta=formatdata();
                pwLog.write("Error: "+datacurenta+newLine);
                pwLog.write(getCustomStackTrace(e));
                // e.printStackTrace(pwLog);
                pwLog.flush();
                pwLog.close();
                REPORT_UTILS.cleanup(connection,stmt,rs,opstmt);
                return;
            }

            File dest_dtl=new File(destFilePath+fileName_dtl);
            try {
                if(destFilePath!="") Files.copy(f2.toPath(),dest_dtl.toPath(), StandardCopyOption.REPLACE_EXISTING);
            } catch (IOException e) {
                e.printStackTrace();
            }
        }

        //create file _ctl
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

            try {
                fw=new FileWriter(f3);

                stmt=connection.createStatement();
                rs=stmt.executeQuery("select line from stg_charges_file_ctl");

                while (rs.next()) {
                    fw.write(rs.getString("line")+System.lineSeparator());
                    fw.flush();
                }
                fw.close();
                rs.close();
                stmt.close();
            }
            catch(Exception e) {
                datacurenta=formatdata();
                pwLog.write("Error: "+datacurenta+newLine);
                pwLog.write(getCustomStackTrace(e));
                // e.printStackTrace(pwLog);
                pwLog.flush();
                pwLog.close();
                REPORT_UTILS.cleanup(connection,stmt,rs,opstmt);
                return;
            }

            File dest_ctl=new File(destFilePath+fileName_ctl);
            try {
                if(destFilePath!="") Files.copy(f3.toPath(),dest_ctl.toPath(), StandardCopyOption.REPLACE_EXISTING);
            } catch (IOException e) {
                e.printStackTrace();
            }
        }

        try{
            datacurenta=formatdata();
            pwLog.write("Info: Update status in table BV_STMT_CHARGES "+datacurenta+newLine);
            pwLog.flush();
            pstm=connection.prepareStatement("update BV_STMT_CHARGES t set chg_status='P' where t.chg_status = 'U'  ");
            pstm.executeUpdate();
            connection.commit();
            pstm.close();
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
