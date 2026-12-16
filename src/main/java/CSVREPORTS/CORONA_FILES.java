package CSVREPORTS;

import UTILS.FileTransfer;
import UTILS.Process;
import UTILS.REPORT_UTILS;
import oracle.jdbc.OracleCallableStatement;
import oracle.jdbc.OracleTypes;
import oracle.sql.NUMBER;

import java.io.File;
import java.io.FileWriter;
import java.io.IOException;
import java.io.PrintWriter;
import java.sql.*;
import java.util.Properties;

//todo E apelata la EOD  si Manual din interfata
//todo RESON Este EOD Sau Manual

//todo LA EOD i se da procesul  Reason=EOD
//todo LA Manual i se da procesul Reasson=Manual
//todo Daca ruleaza fara proces o sa isi ea singura un proces cu status 3 (Rulat pachetul deja inainte cu succes )

public class CORONA_FILES {

    public static final String sPathDev = "select pr_valoare2_EN from bv_parametrii where pr_nume='OUTPUT_DIR_CORONA' and pr_valoare1_en='dev'";
    public static final String sPathUat = "select pr_valoare2_EN from bv_parametrii where pr_nume='OUTPUT_DIR_CORONA' and pr_valoare1_en='uat'";//todo putea sa fie ?
    public static final String sPathProd = "select pr_valoare2_EN from bv_parametrii where pr_nume='OUTPUT_DIR_CORONA' and pr_valoare1_en='prod'";

    private static String newLine = "\r\n";
    private static final int pr_type=4;

    //todo de folosit prepared statements
    public static void main(String[] args) {// ID proces se da totimpu

        //Logging
        String line="";
        String datacurenta= REPORT_UTILS.formatdata();
        PrintWriter pwLog=null;//scrie log
        String filePath="";//locatia unde se scriu fisierele
        String pnumelog="";
        String bovasigHome="";

        //Database
        Statement stmt=null;
        ResultSet rs=null;
        Statement stmt3=null;
        ResultSet rs3=null;
        PreparedStatement stmt2=null;
        ResultSet rs2=null;
        OracleCallableStatement pstmt=null;
        Connection connection = null;
        Properties properties=null;//proprietati conexiune

        Process p=null;//todo procesul care ruleaza ##########
        String runType="";//TEST SAU GSIT
        long processId=-1;//Dat din interfata dupa rulare pachet, sau daca nu e dat cauta unul(POATE A FOST RULAT LA EOD si nu are cum sa imi dea id)


        //todo get home path variable
        /*bovasigHome=System.getenv("HOME");
        if(bovasigHome==null){
            System.out.println("ENVIROMENT VARIABLE HOME NOT PRESENT!");
            return;
        }*/

        pnumelog = "/u01/file_exchange/bovasig/CORONA/LOGS/" + "CORONA_FILES_"+REPORT_UTILS.currentDateLogName()+".log";//todo cam hardcodat, da inainte sa iau filepath din db trebuie sa scriu in log

        if(args.length>=1){
            runType=args[0];//todo GSIT SAU TEST
            if(runType.equals("GSIT")){
                pnumelog = "/u01/file_exchange/bovasig/CORONA/LOGS/" + "CORONA_FILES_"+REPORT_UTILS.currentDateLogName()+".log";//todo cam hardcodat, da inainte sa iau filepath din db trebuie sa scriu in log
            }
        }
        else{
            System.out.println("NOT ENOUGHT INPUT ARGUMENTS");
            return;
        }

        //todo processId dat => apelat de process handler, sau de la manual
        if(args.length>=2){//optional id (ramane -1 , sau ce e dat )
            if(args[1]!=null){
                try {
                    processId = Long.parseLong(args[1]);
                    System.out.println("STARTED RUNNING CORONA PROCESS:"+processId);//daca nu il da, rulat manual => pun functii de luat aici

                }catch(Exception e){
                    System.out.println("NO PROCESS ID GIVEN TO CORONA_FILES!");
                }
            }
        }
        else{
            System.out.println("NO PROCESS ID GIVEN CORONA_FILES");
        }


        //todo log
        try {
            line="Info: "+"Corona files started:"+" "+datacurenta+newLine;
            FileWriter fwLog=new FileWriter(pnumelog);
            pwLog=new PrintWriter(fwLog);
            pwLog.write(line);
            pwLog.flush();
        } catch (IOException e) {
            System.out.println("COULD NOT CREATED LOG FILE!");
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
            //todo Ia datele proces id dat sau gaseste unu cu pachetul deja de rulat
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

        //todo #### PROCESARE MANUALA,  ( APELARE PACHET ) (Daca nu s-a executat pachetul)
        if( p.getStatus().equals("1")){
            try {//todo Functie 1
                String querry = "begin ? := corona_rep_pkg.corona_set(?); end;";
                pstmt=null;
                pstmt = (OracleCallableStatement) connection.prepareCall(querry);
                pstmt.registerOutParameter(1, OracleTypes.VARCHAR);
                pstmt.setNUMBER(2,new NUMBER(p.getId()));
                pstmt.executeUpdate();

                String peroare = pstmt.getString(1);
                if (peroare != null && peroare.compareTo("OK") != 0) {
                    //connection.rollback();//se da in pachet
                    datacurenta= REPORT_UTILS.formatdata();
                    pwLog.write("Error: In corona_rep.corona_set:"+peroare+" "+datacurenta+newLine);
                    pwLog.flush();
                    pwLog.close();
                    REPORT_UTILS.cleanup(connection,stmt,rs,pstmt);
                    return;
                }
                else{
                    //todo Succes pachet 1
                    datacurenta= REPORT_UTILS.formatdata();
                    pwLog.write("Info: Executed corona_rep_pkg.corona_set"+" "+datacurenta+newLine);
                    pwLog.flush();
                    //todo commit se face in pachet
                }
                pstmt.close();
            }
            catch(Exception e){
                datacurenta= REPORT_UTILS.formatdata();
                pwLog.write("Error: In corona_rep_pkg.corona_set"+" "+datacurenta+newLine);
                pwLog.write(REPORT_UTILS.getCustomStackTrace(e));
                pwLog.flush();
                pwLog.close();
                REPORT_UTILS.cleanup(connection,stmt,rs,pstmt);
                return;
            }

            //todo functie 2
            try {
                String querry = "begin ? := corona_rep_pkg.corona_files(?); end;";//
                pstmt=null;
                pstmt = (OracleCallableStatement) connection.prepareCall(querry);
                pstmt.registerOutParameter(1, OracleTypes.VARCHAR);
                pstmt.setNUMBER(2,new NUMBER(p.getId()));
                pstmt.executeUpdate();

                String peroare = pstmt.getString(1);
                if (peroare != null && peroare.compareTo("OK") != 0) {
                    //connection.rollback();//se da in pachet
                    datacurenta= REPORT_UTILS.formatdata();
                    pwLog.write("Error: In corona_rep_pkg.corona_files:"+peroare+" "+datacurenta+newLine);
                    pwLog.flush();
                    pwLog.close();
                    REPORT_UTILS.cleanup(connection,stmt,rs,pstmt);
                    return;
                }
                else{
                    datacurenta= REPORT_UTILS.formatdata();
                    pwLog.write("Info: Executed corona_rep_pkg.corona_files"+" "+datacurenta+newLine);
                    pwLog.flush();
                }
                pstmt.close();
            }
            catch(SQLException e){
                datacurenta= REPORT_UTILS.formatdata();
                pwLog.write("Error: In corona_rep_pkg.corona_files"+" "+datacurenta+newLine);
                pwLog.write(REPORT_UTILS.getCustomStackTrace(e));
                pwLog.flush();
                pwLog.close();
                REPORT_UTILS.cleanup(connection,stmt,rs,pstmt);
                return;
            }
        }
        //todo ### End procesare manuala

        REPORT_UTILS.updateProcessStatus(p.getId(),4,0,null,connection);

        //todo incepe procesare
        filePath+=p.getBankDate()+"/";
        REPORT_UTILS.create_folder(filePath);
        try {
            REPORT_UTILS.golesteDirector(filePath,null);
        }catch(Exception e)
        {
            datacurenta= REPORT_UTILS.formatdata();
            pwLog.write("Error : Could not delete the content of: "+filePath+" "+datacurenta+newLine);
            pwLog.write(REPORT_UTILS.getCustomStackTrace(e));
            pwLog.flush();
            pwLog.close();
            String errMsg=e.getMessage();//sa ia si linia e.getStackTrace()[0].toString()+" "+
            REPORT_UTILS.updateProcessStatus(p.getId(),10,1,errMsg,connection);
            REPORT_UTILS.cleanup(connection,stmt,rs,pstmt);
            return;
        }
        datacurenta= REPORT_UTILS.formatdata();
        pwLog.write("Info: Content of: "+filePath+" was deleted "+datacurenta+newLine);
        pwLog.flush();

        try {
            stmt= connection.createStatement();
            rs=stmt.executeQuery("SELECT COR_ACCOUNT_NUMBER,COR_FILE_NAME FROM CORONA_STATEMENTS");//todo se goloseste de fiecare data
            while(rs.next()){
                String accNo=rs.getString(1);
                String fileName=rs.getString(2);
                datacurenta= REPORT_UTILS.formatdata();
                pwLog.write("Info: Read account number:"+accNo+" and file:"+fileName+" "+datacurenta+newLine);
                pwLog.flush();

                //verificare daca exista fisier
                File f=new File(filePath+fileName);

                if (f.exists() && !f.isDirectory()) {
                    //System.out.println("File allready exits:"+filePath+fileName);
                }
                else{
                    //create file pentru prima data
                    //  System.out.println("NEW FILE CREATED"+filePath+fileName);
                    f.createNewFile();

                    datacurenta= REPORT_UTILS.formatdata();
                    pwLog.write("Info: New file created:"+fileName+" "+datacurenta+newLine);
                    pwLog.flush();

                    //scriere header pentru prima data
                    FileWriter fw=new FileWriter(f,true);

                    stmt3=connection.createStatement();
                    rs3=stmt3.executeQuery("SELECT FILE_LINE FROM STG_CORONA_OUTPUT_FILES WHERE ACCOUNT_NUMBER='HEADER'");//todo Poate sa fei luat o singura data
                    String header="";

                    if(rs3.next()){
                        header=rs3.getString(1);
                    }
                    //System.out.println(header.length());
                    stmt3.close();
                    rs3.close();

                    fw.write(header+System.lineSeparator());
                    //System.out.println("WROTE HEADER");
                    datacurenta= REPORT_UTILS.formatdata();
                    pwLog.write("Info: Wrote header "+datacurenta+newLine);
                    pwLog.flush();
                    fw.flush();
                    fw.close();
                }//end of file nu exista
                //scriere date pentru un cont

                FileWriter fw=new FileWriter(f,true);
                //System.out.println("STARTED WRITING DATA FOR ACCOUNT:"+accNo+" IN FILE:"+fileName);
                datacurenta= REPORT_UTILS.formatdata();
                pwLog.write("Info: Writing data for:"+accNo+" In file:"+fileName+" "+datacurenta+newLine);
                pwLog.flush();

                //todo poate fi scos in afara while
                stmt2=connection.prepareStatement("SELECT FILE_LINE FROM STG_CORONA_OUTPUT_FILES WHERE ACCOUNT_NUMBER=(?) ORDER BY ACCOUNT_NUMBER,LINE_TYPE,AC_ENTRY_SR_NO");
                stmt2.setString(1,accNo);
                rs2=stmt2.executeQuery();
                while(rs2.next()){
                    //scrie in fisier
                    fw.write(rs2.getString(1)+System.lineSeparator());
                    fw.flush();
                }
                fw.close();
                stmt2.close();
                rs2.close();
            }
            //todo UPDATE PROCES, ACUM E FINALIZAT
            REPORT_UTILS.updateProcessStatus(p.getId(), 10, 0,null, connection);//todo update process status, fara eroare
            pwLog.write("Done! "+ REPORT_UTILS.formatdata()+newLine);
            pwLog.flush();
            //pwLog.close();
            System.out.println("Done!");

            //todo Transfer fisiere CORONA
            pwLog.write("Started file transfer! "+ REPORT_UTILS.formatdata()+newLine);
            pwLog.flush();
            FileTransfer.transferCorona(connection,filePath);//sa pun in try ei? (Asa apare o eroare)
            pwLog.write("File transfer ended! "+ REPORT_UTILS.formatdata()+newLine);
            pwLog.flush();
            pwLog.close();
            REPORT_UTILS.cleanup(connection, stmt, rs, pstmt);//curata resurse
        } catch (Exception e) {

            String errMsg=e.getMessage();//sa ia si linia
            //todo update process cu eroare
            REPORT_UTILS.updateProcessStatus(p.getId(),10,1,errMsg,connection);//face functia commit
            REPORT_UTILS.cleanup(connection, stmt, rs, pstmt);
            datacurenta= REPORT_UTILS.formatdata();
            pwLog.write("Error: "+datacurenta+newLine);
            pwLog.write(REPORT_UTILS.getCustomStackTrace(e));
            pwLog.flush();
            pwLog.close();
        }
        finally {//inchide tot sigur
            try {
                if(rs != null) rs.close();
                if(rs2!=null)   rs2.close();
                if(rs3 != null)  rs3.close();
                if(pstmt != null)  pstmt.close();
                if(stmt != null)  stmt.close();
                if(stmt2 != null)  stmt2.close();
                if(stmt3 != null)  stmt3.close();
                if(connection != null) connection.close();
            }
            catch (SQLException e){
                e.printStackTrace();
            }
        }
        //endof try
    }
    //endof main
}
