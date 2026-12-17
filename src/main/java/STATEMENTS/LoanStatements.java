package STATEMENTS;

import UTILS.Process;
import UTILS.ProgressReporter;
import UTILS.REPORT_UTILS;
import oracle.jdbc.OracleCallableStatement;
import oracle.jdbc.OracleTypes;

import java.io.BufferedWriter;
import java.io.File;
import java.io.FileWriter;
import java.io.IOException;
import java.io.PrintWriter;
import java.sql.*;
import java.text.DateFormat;
import java.text.NumberFormat;
import java.text.SimpleDateFormat;
import java.util.Date;
import java.util.*;

//todo extrase pt credite bancare
/*
modificat 11.11.2019 pentru CUAT-2475 --in tag-ul ProductName am afisat product_category in locul coloanei product_description
+ pentru CUAT-2503 -> sa nu mai afiseze -0.00 la solduri

modificat 19.11.2019
pentru CUAT-2582 -> sa imi puna interest_rate cu cate zecimale este in tabel
pentru CUAT-1259 -> iau in calcul pentru soldul final si amount_tag like '%RNOG'
am modificat la adhoc, sa nu mai faca un fisier log cu eroarea nu s-a facut is_eod pentru data bancara, daca nu avem conturi adhoc
am pus in log si calea unde se pun fisierele

modicicat 25.11.2019
pentru CUAT-1822 -> xml-urile adhos ca le puna pe alta cale

modificat 18.03.2020 pentru CPRD-1314 (soldul pentru RNOG)
modificat 23.03.2020 pentru CPRD-1314 (soldul pentru RNOG) (era gresit semnul)
modificat 08.04.2020 pentru CPRD-1314 (am adaugat event-ul REVV -> modifica soldul, o col noua pe tabelele de tranzactii)

modificat 19.06.2020 pentru CPRD-751 -> am pus toate modificarile din functia de regenerare

modificat 03.07.2020 pentru CPRD-751 -> nu am resetat variabila balanta_curenta si pt extrasele fara tranzactii se scria gresit tranzactia cu trn_desc Closing Balance

modificat 13.07.2020 pentru CPRD-751 -> data de pe ultima tranzactie (closing balance) trebuie sa fie data din date_to, mai putin pt conturile inchise unde trebuie sa fie data ultimei tranzactii

modificat 5.7.2021
Whenever a statement exceeds X transactions then the statement XML is to be generated in a separate folder and not batched together with the other statements.

modificat 02.10.2023 pentru CPRD-8715 -> corectare update pe STTM_CUST_STMT_CUSTOM

modificat 12.03.2024 Doru pentru CREQ-871 -> modificat pentru a putea genera extrase loan SME INVEST

modificat 12.03.2026 Andreea pentru CPRD-14680->  REgenerate files under the folder regenerated_statements

*/
public class LoanStatements {

    public static final String sPathDev = "select pr_valoare2_EN from bv_parametrii where pr_nume='LOAN_OUTPUT_DIR' and pr_valoare1_en='dev'";
    public static final String sPathUat = "select pr_valoare2_EN from bv_parametrii where pr_nume='LOAN_OUTPUT_DIR' and pr_valoare1_en='uat'";
    public static final String sPathProd = "select pr_valoare2_EN from bv_parametrii where pr_nume='LOAN_OUTPUT_DIR' and pr_valoare1_en='prod'";

    public  static final String adhoc_PathDev = "select pr_valoare2_EN from bv_parametrii where pr_nume='ADHOC_STATEMENTS_PATH' and pr_valoare1_en='dev'";
    public  static final String adhoc_PathUat = "select pr_valoare2_EN from bv_parametrii where pr_nume='ADHOC_STATEMENTS_PATH' and pr_valoare1_en='uat'";
    public  static final String adhoc_PathProd = "select pr_valoare2_EN from bv_parametrii where pr_nume='ADHOC_STATEMENTS_PATH' and pr_valoare1_en='prod'";

    public static final String sme_PathDev = "select pr_valoare2_EN from bv_parametrii where pr_nume='SME_LOAN_OUTPUT_DIR' and pr_valoare1_en='dev'";
    public static final String sme_PathUat = "select pr_valoare2_EN from bv_parametrii where pr_nume='SME_LOAN_OUTPUT_DIR' and pr_valoare1_en='uat'";
    public static final String sme_PathProd = "select pr_valoare2_EN from bv_parametrii where pr_nume='SME_LOAN_OUTPUT_DIR' and pr_valoare1_en='prod'";
	
	public  static final String regenerate_PathDev = "select pr_valoare2_EN from bv_parametrii where pr_nume='REGENERATE_STATEMENTS_PATH' and pr_valoare1_en='dev'";
    public  static final String regenerate_PathUat = "select pr_valoare2_EN from bv_parametrii where pr_nume='REGENERATE_STATEMENTS_PATH' and pr_valoare1_en='uat'";
    public  static final String regenerate_PathProd = "select pr_valoare2_EN from bv_parametrii where pr_nume='REGENERATE_STATEMENTS_PATH' and pr_valoare1_en='prod'";

    public static  String sqlLoanStmt="select lnst_id, \r\n" +
            " lnst_process, \r\n" +
            " branch_code, \r\n" +
            " account_number, \r\n" +
            " ccy, \r\n" +
            " customer_id, \r\n" +
            " customer_name, \r\n" +
            " product_code, \r\n" +
            " product_category, \r\n" +
            " product_description, \r\n"+
            " lnst_stmt_reason, \r\n" +
            " lnst_stmt_number, \r\n" +
            " lnst_file_name, \r\n" +
            " lnst_status, \r\n" +
            " to_char(lnst_date_from,'dd.mm.yyyy') as date_from, \r\n" +
            " to_char(lnst_date_to,'dd.mm.yyyy') as date_to, \r\n" +
            " lnst_file_path, \r\n" +
            " lnst_errors_number, \r\n" +
            " trim(to_char(lnst_initial_balance,'99,999,999,999,999,990.99')) as initial_balance, \r\n" +
            " trim(to_char(lnst_final_balance,'99,999,999,999,999,990.99')) as final_balance, \r\n" +
            " trim(to_char(lnst_total_cr,'99,999,999,999,999,990.99')) as total_cr, \r\n"+
            " trim(to_char(lnst_total_dr,'99,999,999,999,999,990.99')) as total_dr, \r\n"+
            " stmt_del_method, \r\n"+
            " statement_frequency, \r\n"+
            " adhoc_flag, \r\n" +
            " iban_ac_no, \r\n" +
            " charge_flag, \r\n" +
            " charge_status, \r\n" +
            " first_stmt_of_month, \r\n" +
            " lnst_created_by, \r\n" +
            " lnst_date_created,\r\n" +
            " account_designation, \r\n"+
            " charge_account, \r\n"+
            " case when substr(to_char(nvl(INTEREST_RATE,0.00)),1,1)='.' then '0'||nvl(INTEREST_RATE,0.00) else to_char(nvl(INTEREST_RATE,0.00)) end as INT_RATE, \r\n"+
            " trim(to_char(lnst_accrued_interest,'99,999,999,999,999,990.99')) as accrued_interest"+
            " ,address1" +
            " ,address2" +
            " ,address3" +
            " ,address4" +
            " ,country_desc" +
            " ,postal_code" +
            " ,branch_name " +
            " ,ac_desc "+
            " ,account_status"; //CREQ-871 fromul se pune la apel



    public static String sqlTrn="select branch_code, "+
            " account_number, "+
            " event_code, "+
            " event_desc, "+
            " trn_ref_no, "+
            " to_char(transaction_date,'dd.mm.yyyy') as trn_dt, "+
            " to_char(value_date,'dd.mm.yyyy') as value_date, "+
            " trn_desc, "+
            " trim(to_char(transaction_amt,'99,999,999,999,990.99')) as trn_amt, "+
            " trim(to_char(balanta_curenta,'99,999,999,999,990.99')) as balanta_curenta, "+ //adaugat 19.06.2020 pentru CPRD-751
            " trim(to_char(exch_rate,'99,999,999,999,990.9999')) as exch_rt, "+
            " incr_decr_flag, "+
            " event_seq_no ,"+
            " rnog_trn_component_type ";//adaugat 08.04.2020 pentru CPRD-1314

    public static String sqlTrn3="select lnst_id,"+
			" branch_code, "+
            " account_number, "+
            " event_code, "+
            " event_desc, "+
            " trn_ref_no, "+
            " to_char(transaction_date,'dd.mm.yyyy') as trn_dt, "+
            " to_char(value_date,'dd.mm.yyyy') as value_date, "+
            " trn_desc, "+
            " trim(to_char(transaction_amt,'99,999,999,999,990.99')) as trn_amt, "+
            " trim(to_char(balanta_curenta,'99,999,999,999,990.99')) as balanta_curenta, "+ //adaugat 19.06.2020 pentru CPRD-751
            " trim(to_char(exch_rate,'99,999,999,999,990.9999')) as exch_rt, "+
            " incr_decr_flag, "+
            " event_seq_no ,"+
            " rnog_trn_component_type ";//adaugat pentru CPRD-14680, regenerare de extrase pentru acelasi cont 

    //public static String updateStatement="update bv_loan_statements a set a.lnst_status=? where account_number=? and lnst_file_name=?";
    public static String updateStatement="update bv_loan_statements a set a.lnst_status=? where lnst_id=?";
    public static String updateStatementSME="update bv_loan_regenerate a set a.lnst_status=? where lnst_id=?"; //CREQ-871
    public static String updateStatementREG="update bv_loan_regenerate a set a.lnst_status=? where lnst_id=?"; // CPRD-14680

    /*public static String sqlTrn2="select branch_code, " +
            " account_number, " +
            " event_code, " +
            " trim(to_char(amount,'99999999999990.99')) as trn_amount, " +
            " event_seq_no, " +
            " trim(to_char(exch_rate,'99,999,999,999,990.9999')) as exch_rt, " +
            " component_name, " +
            " component_desc, " +
            " dr_acc_role, " +
            " cr_acc_role, " +
            " event_code, "+
            " to_char(execution_date,'dd.mm.yyyy') as execution_date, " +
            " amount_tag " +
            " from  stg_cltb_event_entries " +
            " where account_number=? "+
            //" and branch_code=? "+ // --modificat 07.02.2020
            " and event_code=? "+
            " and value_date= to_date(?,'dd.mm.yyyy') "+ /// execution_date= to_date(?,'dd.mm.yyyy') "+
            " and event_seq_no=to_number(?) "+
            " order by event_entry_sr_no";
	*/ // ---> modificat 30.03.2020 -> pentru CPRD-1329 (sa imi faca suma pe componenta Interest)

    public static String sqlTrn2="select  " +
            " account_number, " +
            " trim(to_char(amount,'99999999999990.99')) as trn_amount,   " +
            " component_name,  " +
            " component_desc,  " +
            " dr_acc_role,  " +
            " cr_acc_role,  " +
            " amount_tag  " +
            " from  " +
            " (select sum(amount) over (partition by account_number,event_code,component_desc,event_seq_no order by account_number)as amount, " +
            " row_number() over (partition by account_number,event_code,component_desc,event_seq_no order by account_number) as rn " +
            " ,account_number " +
            " ,component_desc,component_name, " +
            " dr_acc_role,  " +
            " cr_acc_role, " +
            " amount_tag ,event_entry_sr_no "; //CREQ-871 fromul se pune la apel

    public static String sqlTrn4="select  " +
	        " lnst_id, " +
            " account_number, " +
            " trim(to_char(amount,'99999999999990.99')) as trn_amount,   " +
            " component_name,  " +
            " component_desc,  " +
            " dr_acc_role,  " +
            " cr_acc_role,  " +
            " amount_tag  " +
            " from  " +
            " (select sum(amount) over (partition by lnst_id, account_number,event_code,component_desc,event_seq_no order by account_number)as amount, " +
            " row_number() over (partition by lnst_id, account_number,event_code,component_desc,event_seq_no order by account_number) as rn " +
			" ,lnst_id " +
            " ,account_number " +
            " ,component_desc,component_name, " +
            " dr_acc_role,  " +
            " cr_acc_role, " +
            " amount_tag ,event_entry_sr_no "; //adaugat pentru CPRD-14680, regenerare de extrase pentru acelasi cont

    private static String newLine = "\r\n";
    private static int pr_type=3;

    public static void main(String[] args){
        //todo 1.connecting DB
        Connection connection = null;
        Properties properties=null;//properietati conexiune
        Statement stmt=null;
        ResultSet rs=null;
        Statement stmt1=null;
        ResultSet rs1=null;
        Statement stmt2=null;
        ResultSet rs2=null;
        PreparedStatement pstmt=null;
        PreparedStatement pstm2=null;
        PreparedStatement pstm3=null;
        PreparedStatement pstmtUpdateAdhoc=null;
        OracleCallableStatement opstmt=null;
        String xml_output="";
        String schemaName="";

        Process p=null;//todo procesul care ruleaza(ASTA LA BATCH)
        String enviroment="";//TEST SAU GSIT
        long processId=-1;//todo poate sa ii dea id proces pentru care s-a rulat pachetul
        long idProcessAdhoc=-1;//pt update id process adhoc (cand da crash)

        //log and other
        String run_type=null;
        String datacurenta= REPORT_UTILS.formatdata();
        String pnumelog=null;
        String line=null;
        PrintWriter pwLog=null;
        String brachCodeDat=null;//todo branch code dat cand sa ruleze pe mediul de test, gen     argumente   batch Test 391
        String bankDate=null;
        LinkedHashMap<String,String> adresa=null;
        String xmlBankBIC=null;

        NumberFormat format_sold =NumberFormat.getInstance(Locale.US);
        format_sold.setMaximumFractionDigits(2);
        format_sold.setMinimumFractionDigits(2);
        //SimpleDateFormat dateFormat = new SimpleDateFormat("yyyyMMdd");


        //todo write log
        /*String bovasigHome=System.getenv("HOME");
        if(bovasigHome==null){
            System.out.println("ENVIROMENT VARIABLE HOME NOT PRESENT!");
            return;
        }*/

        if(args.length>=2){
            enviroment=args[0];//todo GSIT SAU TEST
            if(!enviroment.equals("GSIT") && !enviroment.equals("TEST") && !enviroment.equals("DEV")){
                System.out.println("Enviroment must be GSIT OR TEST or DEV");
                return;
            }
            run_type=args[1];//todo batch sau adhoc
            if(!run_type.equals("adhoc") &&!run_type.equals("batch") && !run_type.equals("smeinvest") && !run_type.equals("regenerate")){
                System.out.println("Runtype must be batch or adhoc or smeinvest or regenerate"); // CPRD-14680 Andreea
                return;}
                if(enviroment.equals("TEST")){
                    if(run_type.equals("smeinvest")){ //CREQ-871 Doru
                        pnumelog="/u01/file_exchange/bovasig/XmlOutput/LOGS/"+"XmlSMELoan_"+ REPORT_UTILS.currentDateLogName()+".log";
                    } else {
                        pnumelog="/u01/file_exchange/bovasig/XmlOutput/LOGS/"+"XmlLoan_"+ REPORT_UTILS.currentDateLogName()+".log";}
                }
                if(enviroment.equals("GSIT")){
                    if(run_type.equals("smeinvest")){ //CREQ-871 Doru
                        pnumelog="/u01/file_exchange/bovasig/XmlOutput/LOGS/"+"XmlSMELoan_"+ REPORT_UTILS.currentDateLogName()+".log";
                    } else {
                        pnumelog="/u01/file_exchange/bovasig/XmlOutput/LOGS/"+"XmlLoan_"+ REPORT_UTILS.currentDateLogName()+".log";}
                }
                if(enviroment.equals("DEV")){ //CREQ-871 Doru
                    if(run_type.equals("smeinvest")){
                        pnumelog="/export/home/oracle/bovasig_home/"+"XmlSMELoan_"+ REPORT_UTILS.currentDateLogName()+".log";}
                    else {
                        pnumelog="/export/home/oracle/bovasig_home/"+"XmlLoan_"+ REPORT_UTILS.currentDateLogName()+".log";}
                }
        }
        else{
            System.out.println("NOT ENOUGHT INPUT ARGUMENTS");
            return;
        }

        //se opreste daca nu dau pidprocess pentru smeinvest si batch
        if(args.length>=3){
            if(args[2]!=null){
                try {
                    processId = Long.parseLong(args[2]);
                    System.out.println("STARTED XMLOAN PROCESS:"+processId);

                }catch(Exception e){
                    System.out.println("NO PROCESS ID GIVEN TO XMLLOAN!");
                }
            }
        }
        else{
            System.out.println("NO PROCESS ID GIVEN XMLLOAN");
        }

        //todo create file log
        try {
            line = "Info: " + "Loan statements started:" + " " + datacurenta + newLine;
            FileWriter fwLog = new FileWriter(pnumelog);
            pwLog = new PrintWriter(fwLog);
            pwLog.write(line);
            pwLog.flush();
        } catch (IOException e) {
            e.printStackTrace();
            return;
        }

        //se opreste daca nu dau pidprocess pentru smeinvest sau batch
        if(!run_type.equals("adhoc") &&!run_type.equals("regenerate") && (processId==-1)) { //CREQ-871  --CPRD-14680 Andreea
            pwLog.write("PROCESS ID NEEDED WHEN RUNNING BATCH EOD!");
            pwLog.flush();
            return;
        }

        //todo parsare xml
        datacurenta = REPORT_UTILS.formatdata();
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
            datacurenta = REPORT_UTILS.formatdata();
            pwLog.write("Error: couldn't parse the initaplicbovasig.xml file " + datacurenta + newLine);
            pwLog.write(REPORT_UTILS.getCustomStackTrace(e));
            pwLog.flush();
            pwLog.close();
            return;
        }

        datacurenta = REPORT_UTILS.formatdata();
        pwLog.write("Info: Connecting to database " + " " + datacurenta + newLine);
        pwLog.flush();
        try {
            connection = REPORT_UTILS.getDatabaseConnection(properties.get("database").toString(),properties.get("username").toString(),properties.get("password").toString(), properties.get("ip").toString(), properties.get("port").toString());
        } catch (Exception e) { //SQLException
            datacurenta = REPORT_UTILS.formatdata();
            pwLog.write("Error: Connecting to Oracle database " + datacurenta + newLine);
            pwLog.write(REPORT_UTILS.getCustomStackTrace(e));
            pwLog.flush();
            pwLog.close();
            return;
        }

        datacurenta= REPORT_UTILS.formatdata();
        pwLog.write("Info: Connected to database "+" "+datacurenta+newLine);
        pwLog.flush();

        datacurenta = REPORT_UTILS.formatdata();
        pwLog.write("Info: Getting File_Path " + " " + datacurenta + newLine);
        pwLog.flush();


        try {
            stmt = connection.createStatement();
            if (run_type.equals("batch")) {
                if (properties.get("systemtype").toString().equals("dev")) {
                    rs = stmt.executeQuery(sPathDev);
                } else if (properties.get("systemtype").toString().equals("uat")) {
                    rs = stmt.executeQuery(sPathUat);
                } else if (properties.get("systemtype").toString().equals("prod")) {
                    rs = stmt.executeQuery(sPathProd);
                }
            } else if (run_type.equals("adhoc")) {//sunt pe adhoc
                if (properties.get("systemtype").toString().equals("dev")) {
                    rs = stmt.executeQuery(adhoc_PathDev);
                } else if (properties.get("systemtype").toString().equals("uat")) {
                    rs = stmt.executeQuery(adhoc_PathUat);
                } else if (properties.get("systemtype").toString().equals("prod")) {
                    rs = stmt.executeQuery(adhoc_PathProd);
                }
            }
            else if (run_type.equals("smeinvest"))  { //CREQ-871
                if (properties.get("systemtype").toString().equals("dev")) {
                    rs = stmt.executeQuery(sme_PathDev);
                } else if (properties.get("systemtype").toString().equals("uat")) {
                    rs = stmt.executeQuery(sme_PathUat);
                } else if (properties.get("systemtype").toString().equals("prod")) {
                    rs = stmt.executeQuery(sme_PathProd);
                }
            }
            else if (run_type.equals("regenerate"))  { //CPRD-14680
                if (properties.get("systemtype").toString().equals("dev")) {
                    rs = stmt.executeQuery(regenerate_PathDev);
                } else if (properties.get("systemtype").toString().equals("uat")) {
                    rs = stmt.executeQuery(regenerate_PathUat);
                } else if (properties.get("systemtype").toString().equals("prod")) {
                    rs = stmt.executeQuery(regenerate_PathProd);
                }
            }


            xml_output = "";
            while (rs.next()) {
                xml_output = rs.getString(1);
            }
            stmt.close();
            rs.close();
        } catch (SQLException e) {
            datacurenta = REPORT_UTILS.formatdata();
            pwLog.write("Error: Getting File_Path " + datacurenta + newLine);
            pwLog.write(REPORT_UTILS.getCustomStackTrace(e));
            pwLog.flush();
            pwLog.close();
            REPORT_UTILS.cleanup(connection, stmt, rs, null);
            return;
        }


        datacurenta = REPORT_UTILS.formatdata();
        pwLog.write("Info: File_Path: " +xml_output+ " " + datacurenta + newLine);
        pwLog.flush();



        //creez folderul LOANS pe calea pentru adhoc
        if (run_type.equals("adhoc")) {
            datacurenta = REPORT_UTILS.formatdata();
            line = "Info: " + "Creating " + xml_output + " folder started. " + datacurenta + newLine;
            pwLog.write(line);
            pwLog.flush();

            if ((new File(xml_output)).exists()) { //+"/LOANS"
                datacurenta = REPORT_UTILS.formatdata();
                line = "Info: " + xml_output + " folder exist. " + datacurenta + newLine;
                pwLog.write(line);
                pwLog.flush();
            } else {
                (new File(xml_output)).mkdirs(); //+"/LOANS"
                datacurenta = REPORT_UTILS.formatdata();
                line = "Info: " + "Creating " + xml_output + " folder finished. " + datacurenta + newLine;
                pwLog.write(line);
                pwLog.flush();
            }
            //xml_output=xml_output+"/LOANS";
            if (!new File(xml_output).exists())//daca nu s-a creat folderul atunci eroare si return
            {
                //nu a putut sa faca fisierul
                datacurenta = REPORT_UTILS.formatdata();
                line = "Error: Couldn't create " + xml_output + " folder. " + datacurenta + newLine;
                pwLog.write(line);
                pwLog.flush();
                pwLog.close();
                return;
            }
        }  

        //todo select schema de folosit
        datacurenta = REPORT_UTILS.formatdata();
        line = "Info: Reading schema name started  " + datacurenta + newLine;
        pwLog.write(line);
        pwLog.flush();

        try {
            schemaName = REPORT_UTILS.getSchemaName(connection);
        } catch (Exception e) {
            datacurenta = REPORT_UTILS.formatdata();
            line = "SQL Error In table bv_system_parameters: Failed to get SCHEMA_NAME " + datacurenta + newLine;
            pwLog.write(line);
            pwLog.write(REPORT_UTILS.getCustomStackTrace(e));
            pwLog.flush();
            pwLog.close();
            return;
        }

        if (!run_type.equals("adhoc") && !run_type.equals("regenerate")) {   //CREQ-871 //CPRD-14680 Andreea

            try {    //CREQ-871 verificari adaugate
                if (processId==-1){
                    throw new Exception("Process id must be given for run type batch or smeinvest.");
                }
                p=REPORT_UTILS.verifyProcessToRun(connection,pr_type,processId);
                if (p == null) {
                    throw new Exception("There are no processes to run right now.");
                }
                if((run_type.equals("batch") && !p.getReason().equals("EOD")) || (run_type.equals("smeinvest") && !p.getReason().equals("smeinvest"))) 
                {
                    throw new Exception("Process run reason wrong: " + p.getReason() + " for given run type parameter: "+run_type);
                }
                if(!p.getType().equals(String.valueOf(pr_type))){
                    throw new Exception("Given process is not a Loan process.");
                }
                if (!p.getStatus().equals("3")) {
                    throw new Exception("Given process id has status: "+ p.getStatus());
                }

                //sau din interfata
            } catch (Exception e) {
                datacurenta = REPORT_UTILS.formatdata();
                pwLog.write("Error: "+datacurenta + " " + e.getMessage() +newLine);
                pwLog.write(REPORT_UTILS.getCustomStackTrace(e));
                pwLog.flush();
                pwLog.close();
                REPORT_UTILS.cleanup(connection,stmt,rs,opstmt);
                return;
            }

            REPORT_UTILS.updateProcessStatus(p.getId(), 4, 0, null, connection);//CLASA IN PROCESARE

            DateFormat dfAnLunaZi = new SimpleDateFormat("yyyyMMdd");
            String datacurentaAnLunaZi = dfAnLunaZi.format(new Date());

            datacurenta = REPORT_UTILS.formatdata();
            line = "Info: " + "Creating " + datacurentaAnLunaZi + "_" + (brachCodeDat == null ? "" : brachCodeDat + "_") + "_" + bankDate + " folder started. " + datacurenta + newLine;
            pwLog.write(line);
            pwLog.flush();

            xml_output = xml_output + datacurentaAnLunaZi + "_" + (p.getBranch() == "" ? "" : p.getBranch() + "_") + p.getBankDate();


            if (!new File(xml_output).exists()) {
                new File(xml_output).mkdirs(); //adaugat 19.06.2020 mkdirs
            }
            if (!new File(xml_output).exists()) {
                //nu a putut sa faca fisierul
                datacurenta = REPORT_UTILS.formatdata();
                line = "Error: Couldn't create " + xml_output + " folder. " + datacurenta + newLine;
                pwLog.write(line);
                pwLog.flush();
                pwLog.close();
                REPORT_UTILS.updateProcessStatus(p.getId(), 10, 1, null, connection); //statusul 10 daca avem eroare --adaugat 19.06.2020
                return;
            }

            if (run_type.equals("batch")) {  //CREQ-871
                //todo crearea folderelor child in care se pun xlm-urile
                datacurenta = REPORT_UTILS.formatdata();
                line = "Info: " + "Creating group_by_ACCOUNT folder started. " + datacurenta + newLine;
                pwLog.write(line);
                pwLog.flush();

                if ((new File(xml_output + "/group_by_ACCOUNT")).exists()) {
                    System.out.println(" group_by_ACCOUNT folder exist ");
                    datacurenta = REPORT_UTILS.formatdata();
                    line = "Info: " + "group_by_ACCOUNT folder exist. " + datacurenta + newLine;
                    pwLog.write(line);
                    pwLog.flush();
                } else {
                    (new File(xml_output + "/group_by_ACCOUNT")).mkdir();
                    System.out.println("Creating group_by_ACCOUNT folder finished");
                    datacurenta = REPORT_UTILS.formatdata();
                    line = "Info: " + "Creating group_by_ACCOUNT folder finished. " + datacurenta + newLine;
                    pwLog.write(line);
                    pwLog.flush();
                }

                datacurenta = REPORT_UTILS.formatdata();
                line = "Info: " + "Creating group_by_BRANCH folder started. " + datacurenta + newLine;
                pwLog.write(line);
                pwLog.flush();

                if ((new File(xml_output + "/group_by_BRANCH")).exists()) {
                    System.out.println("group_by_BRANCH folder exist ");
                    datacurenta = REPORT_UTILS.formatdata();
                    line = "Info: " + "group_by_BRANCH folder exist. " + datacurenta + newLine;
                    pwLog.write(line);
                    pwLog.flush();
                } else {
                    (new File(xml_output + "/group_by_BRANCH")).mkdir();
                    System.out.println("Creating group_by_BRANCH folder finished.");
                    datacurenta = REPORT_UTILS.formatdata();
                    line = "Info: " + "Creating group_by_BRANCH folder finished. " + datacurenta + newLine;
                    pwLog.write(line);
                    pwLog.flush();
                }

                datacurenta = REPORT_UTILS.formatdata();
                line = "Info: " + "Creating group_by_ADDRESS folder started. " + datacurenta + newLine;
                pwLog.write(line);
                pwLog.flush();

                if ((new File(xml_output + "/group_by_ADDRESS")).exists()) {
                    System.out.println("group_by_ADDRESS folder exist. ");
                    datacurenta = REPORT_UTILS.formatdata();
                    line = "Info: " + "group_by_ADDRESS folder exist. " + datacurenta + newLine;
                    pwLog.write(line);
                    pwLog.flush();
                } else {
                    (new File(xml_output + "/group_by_ADDRESS")).mkdir();
                    System.out.println("Creating group_by_ADDRESS folder finished.");
                    datacurenta = REPORT_UTILS.formatdata();
                    line = "Info: " + "Creating group_by_ADDRESS folder finished. " + datacurenta + newLine;
                    pwLog.write(line);
                    pwLog.flush();
                }

                datacurenta = REPORT_UTILS.formatdata();
                line = "Info: " + "Creating XML folder started. " + datacurenta + newLine;
                pwLog.write(line);
                pwLog.flush();

                if ((new File(xml_output + "/XML")).exists()) {
                    System.out.println("XML folder exist.");
                    datacurenta = REPORT_UTILS.formatdata();
                    line = "Info: " + "XML folder exist. " + datacurenta + newLine;
                    pwLog.write(line);
                    pwLog.flush();
                } else {
                    (new File(xml_output + "/XML")).mkdir();
                    System.out.println("Creating XML folder finished.");
                    datacurenta = REPORT_UTILS.formatdata();
                    line = "Info: " + "Creating XML folder finished. " + datacurenta + newLine;
                    pwLog.write(line);
                    pwLog.flush();
                }


                //todo folder Large_Xml_Statements 05.05.2021 - mail Busuttil: BOVAsig Pending CR & DEV Refresh
                datacurenta = REPORT_UTILS.formatdata();
                line = "Info: " + "Creating Large_Xml_Statements folder started. " + datacurenta + newLine;
                pwLog.write(line);
                pwLog.flush();

                if ((new File(xml_output + "/Large_Xml_Statements")).exists()) {
                    System.out.println("Large_Xml_Statements folder exist. ");
                    datacurenta = REPORT_UTILS.formatdata();
                    line = "Info: " + "Large_Xml_Statements folder exist. " + datacurenta + newLine;
                    pwLog.write(line);
                    pwLog.flush();
                } else {
                    (new File(xml_output + "/Large_Xml_Statements")).mkdir();
                    System.out.println("Creating Large_Xml_Statements folder finished.");
                    datacurenta = REPORT_UTILS.formatdata();
                    line = "Info: " + "Creating Large_Xml_Statements folder finished. " + datacurenta + newLine;
                    pwLog.write(line);
                    pwLog.flush();
                }
            }
        }//todo ADHOOOOOOOOOOOOC
        else if (run_type.equals("adhoc")){ //for adhoc --CPRD-14680 Andreea

            boolean avem_conturi = false;
            try {
                String sqlConturiAdhoc = "select a.branch_code " +
                        " , t.cust_ac_no " +
                        " , t.seq_no " +
                        " , case when reason='C' then 'Customer' when reason='I' then 'Internal Purpose' end as reason " +
                        " from " + schemaName + ".STTM_CUST_STMT_CUSTOM t " +
                        " inner join " + schemaName + ".CLTB_ACCOUNT_APPS_MASTER a on t.cust_ac_no=a.account_number " +
                        " where t.status = 'U' AND t.auth_stat ='A' and t.record_stat = 'O' and t.print_mode='I'";
                stmt = connection.createStatement();
                rs = stmt.executeQuery(sqlConturiAdhoc);
                String query = "begin ? :=loan_statements.loan_accounts_set(?,?,?,?,?,?,?); end;";
                opstmt = (OracleCallableStatement) connection.prepareCall(query);
                while (rs.next()) {

                    if (!avem_conturi) { //verific doar la prima bucla
                        //verific daca s-a rulat is_eod pentru data bancara (prev_ank_date din fcbov) ---> adaugat pe 30.10.2019
                        String sql_eod_done = " select case when count(*)>0 then 'true' else 'false' end as ready from (" +
                                " select * from bv_run_log " +
                                " where lg_bank_date =(select prev_working_day from " + schemaName + ".sttm_dates " + //iau prev_bank_date pentru sucursala din bovsecurity (head office branch code)
                                " where branch_code ='301') " + // nvl((select ho_branch_code from bovsecurity.bv_system_parameters where type='FCUBE'),301) "+ //
                                " and lg_desc='End' " +
                                " and lg_program='is_eod')";

                        Statement stmt_eod = null;
                        ResultSet rs_eod = null;
                        String ready = "";
                        try {
                            stmt_eod = connection.createStatement();
                            rs_eod = stmt_eod.executeQuery(sql_eod_done);
                            while (rs_eod.next()) {
                                ready = rs_eod.getString(1);
                            }
                            stmt_eod.close();
                            rs_eod.close();

                            if (ready.equals("false")) {
                                //nu s-a rulat is_eod pt data bancara curenta (din baza de raportare) ---> ar trebui sa dau eroare.
                                datacurenta = REPORT_UTILS.formatdata();
                                pwLog.write("Error: is_eod not run for current bank date! " + datacurenta + newLine);
                                pwLog.flush();
                                pwLog.close();
                                return;
                            }
                        } catch (Exception e) {
                            datacurenta = REPORT_UTILS.formatdata();
                            pwLog.write("Error: Couldn't determin is_eod is done " + datacurenta + newLine);
                            e.printStackTrace();
                            pwLog.flush();
                            pwLog.close();
                            return;
                        }
                    }

                    //todo cate un proces
                    avem_conturi = true;
                    datacurenta = REPORT_UTILS.formatdata();
                    line = "Info: loan_statements.loan_accounts_set run for account number " + rs.getString("cust_ac_no") + "  branch " + rs.getString("branch_code") + " " + datacurenta + newLine;
                    pwLog.write(line);
                    pwLog.flush();
                    //todo apeleaza pachet
                    opstmt.registerOutParameter(1, OracleTypes.VARCHAR);
                    opstmt.setNull(2, OracleTypes.NUMBER);
                    opstmt.registerOutParameter(2, OracleTypes.NUMBER);
                    opstmt.setNull(3, OracleTypes.DATE);
                    opstmt.registerOutParameter(3, OracleTypes.DATE);
                    opstmt.setString(4, "admin");
                    opstmt.setString(5, null);//GSIT
                    opstmt.setString(6, run_type);
                    opstmt.setString(7, rs.getString("cust_ac_no"));
                    opstmt.setString(8, rs.getString("reason")); //"test"); //motivul
                    opstmt.execute();

                    String peroare = opstmt.getString(1);
                    if (peroare != null && peroare.compareTo("OK") != 0) {//todo ruleaza pachet pt fiecare cont adhoc in parte
                        connection.rollback();
                        datacurenta = REPORT_UTILS.formatdata();
                        pwLog.write("Error: In loan_statements.loan_accounts_set:" + peroare + " " + datacurenta + newLine);
                        pwLog.flush();
                        //pwLog.close();
                        //REPORT_UTILS.cleanup(conn,stmt,rs,opstmt);
                        //return;

                        //update with status E
                        stmt1 = connection.createStatement();//prepared statement
                        stmt1.executeUpdate("update " + schemaName + ".STTM_CUST_STMT_CUSTOM t set stmt_status='E', status='P' where t.status = 'U' AND t.auth_stat ='A' and t.record_stat = 'O' and t.print_mode='I' " +
                                " and cust_ac_no='" + rs.getString("cust_ac_no") + "' and seq_no=" + rs.getInt("seq_no")); //CPRD-8715
                        connection.commit();
                        stmt1.close();
                    } else {//update processing
                        stmt1 = connection.createStatement();//prepared statement
                        stmt1.executeUpdate("update " + schemaName + ".STTM_CUST_STMT_CUSTOM t set status='W' where t.status = 'U' AND t.auth_stat ='A' and t.record_stat = 'O' and t.print_mode='I' " +
                                " and cust_ac_no='" + rs.getString("cust_ac_no") + "' and seq_no=" + rs.getInt("seq_no")); //CPRD-8715
                        connection.commit();
                        stmt1.close();
                        datacurenta = REPORT_UTILS.formatdata();
                        pwLog.write("Info: Executed loan_statements.loan_accounts_set" + " " + datacurenta + newLine);
                        pwLog.flush();
                    }
                }
                rs.close();
                stmt.close();
                opstmt.close();
                if (avem_conturi == false) {
                    File file = new File(pnumelog);
                    System.out.println(pnumelog);
                    pwLog.close(); //adaugat 12.05.2020 --inchid log-ul sa sterg fisierul
                    file.delete();
                    REPORT_UTILS.cleanup(connection, stmt, rs, opstmt);
                    return;
                }
            } catch (Exception e) {
                datacurenta = REPORT_UTILS.formatdata();
                pwLog.write("SQL Error In table STTM_CUST_STMT_CUSTOM " + datacurenta + newLine);
                pwLog.write(REPORT_UTILS.getCustomStackTrace(e));
                pwLog.flush();
                pwLog.close();
                REPORT_UTILS.cleanup(connection, stmt, rs, opstmt);
                return;
            }

        } else  {           
				if (!new File(xml_output).exists()) {
                new File(xml_output).mkdirs(); //adaugat 19.06.2020 mkdirs
            }
            if (!new File(xml_output).exists()) {
                //nu a putut sa faca fisierul
                datacurenta = REPORT_UTILS.formatdata();
                line = "Error: Couldn't create " + xml_output + " folder. " + datacurenta + newLine;
                pwLog.write(line);
                pwLog.flush();
                pwLog.close();
                REPORT_UTILS.cleanup(connection, stmt, rs, opstmt);
                return;
            }
		} //CPRD-14680 andreea, adaugat pentru a crea fisierul daca nu exista deja

        //todo getting extra info
        datacurenta= REPORT_UTILS.formatdata();
        line="Info: Reading extra info "+datacurenta+newLine;
        pwLog.write(line);
        pwLog.flush();

        try {
            stmt=connection.createStatement();
            rs=stmt.executeQuery("select pr_valoare1_ro from bv_parametrii t " +
                    " where pr_nume='BANK_BIC' and pr_id=1");
            while(rs.next()){
                xmlBankBIC=rs.getString("pr_valoare1_ro");
                if(xmlBankBIC==null)xmlBankBIC="";
            }
            rs.close();
            stmt.close();
            adresa=REPORT_UTILS.getAdresaBanca(connection);
        } catch (Exception e) {
            datacurenta= REPORT_UTILS.formatdata();
            line=" Error: Reading extra info. "+datacurenta+newLine;
            pwLog.write(line);
            pwLog.write(REPORT_UTILS.getCustomStackTrace(e));
            pwLog.flush();
        }

        String localSqlLoanStmt = sqlLoanStmt;
        String localSqlTrn = sqlTrn;
        String localSqlTrn2 = sqlTrn2;
        String localSqlTrn3 = sqlTrn3;
        String localSqlTrn4 = sqlTrn4;

        if(run_type.equals("batch")){  //CREQ-871 Doru
            localSqlLoanStmt = localSqlLoanStmt + " from bv_loan_statements where lnst_status=1 and  lnst_process= " +  processId;
            localSqlTrn = localSqlTrn + " from stg_loan_transactions where account_number=? order by event_seq_no,rnog_trn_component_type" ;
            localSqlTrn2 = localSqlTrn2 +  " from stg_cltb_event_entries " +
                    " where account_number=?  " +
                    " and event_code=?  " +
                    " and value_date= to_date(?,'dd.mm.yyyy') " +
                    " and event_seq_no=to_number(?) " +
                    " and rnog_trn_component_type=?"+
                    " ) where rn=1 " +
                    " order by event_entry_sr_no";

        }
        if(run_type.equals("adhoc")){  //CREQ-871 Doru
            localSqlLoanStmt = localSqlLoanStmt + " from bv_loan_statements where lnst_status=1 ";
            localSqlTrn = localSqlTrn + " from stg_loan_transactions where account_number=? order by event_seq_no,rnog_trn_component_type" ;
            localSqlTrn2 = localSqlTrn2 +  " from stg_cltb_event_entries " +
                    " where account_number=?  " +
                    " and event_code=?  " +
                    " and value_date= to_date(?,'dd.mm.yyyy') " +
                    " and event_seq_no=to_number(?) " +
                    " and rnog_trn_component_type=?"+
                    " ) where rn=1 " +
                    " order by event_entry_sr_no";
        }
        if(run_type.equals("smeinvest")){  //CREQ-871 Doru
            localSqlLoanStmt = localSqlLoanStmt + " from bv_loan_regenerate where lnst_status=1 and  lnst_process= " +  processId;
            localSqlTrn = localSqlTrn + " from stg_loan_trn where account_number=? order by event_seq_no,rnog_trn_component_type" ;
            localSqlTrn2 = localSqlTrn2 +  " from stg_cltb_trn " +
                    " where account_number=?  " +
                    " and event_code=?  " +
                    " and value_date= to_date(?,'dd.mm.yyyy') " +
                    " and event_seq_no=to_number(?) " +
                    " and rnog_trn_component_type=?"+
                    " ) where rn=1 " +
                    " order by event_entry_sr_no";
        }
        if(run_type.equals("regenerate")){  //CPRD-14680 Andreea
            localSqlLoanStmt = localSqlLoanStmt + " from bv_loan_regenerate b where lnst_status=1 "; //CPRD-14680 Andreea
            localSqlTrn3 = localSqlTrn3 + " from stg_loan_trn_reissue where lnst_id=? order by event_seq_no,rnog_trn_component_type" ;
            localSqlTrn4 = localSqlTrn4 +  " from stg_cltb_trn_reissue " +
                    " where lnst_id=?  " +
                    " and event_code=?  " +
                    " and value_date= to_date(?,'dd.mm.yyyy') " +
                    " and event_seq_no=to_number(?) " +
                    " and rnog_trn_component_type=?"+
                    " ) where rn=1 " +
                    " order by event_entry_sr_no";
        }


        try 
		{
            String activeLoanSql = run_type.equals("regenerate")
                    ? localSqlLoanStmt
                    : localSqlLoanStmt + (run_type.equals("adhoc") ? " and nvl(adhoc_flag,'N')='Y'" : " and nvl(adhoc_flag,'N')<>'Y'");
            int totalLoanStatements = -1;
            try (Statement countStmt = connection.createStatement();
                 ResultSet countRs = countStmt.executeQuery("select count(*) from (" + activeLoanSql + ")")) {
                if (countRs.next()) {
                    totalLoanStatements = countRs.getInt(1);
                }
            } catch (SQLException ignored) {
                totalLoanStatements = -1;
            }
            ProgressReporter.generationPhaseStart(totalLoanStatements, xml_output);

            if (run_type.equals("regenerate")){ //CPRD-14680 Andreea
			PreparedStatement stmtLoan=connection.prepareStatement(localSqlLoanStmt);
            stmt=stmtLoan;
            stmtLoan.setFetchSize(500);
			rs =stmtLoan.executeQuery();
		} else {
            PreparedStatement stmtLoan=connection.prepareStatement(localSqlLoanStmt+(run_type.equals("adhoc") ? " and nvl(adhoc_flag,'N')='Y'" : " and nvl(adhoc_flag,'N')<>'Y'"));
            stmt=stmtLoan;
            stmtLoan.setFetchSize(500);
            rs =stmtLoan.executeQuery();
		}
		
		if (run_type.equals("regenerate")){
            pstmt=connection.prepareStatement(localSqlTrn3);
		} else
		{
			pstmt = connection.prepareStatement(localSqlTrn);
		}
        pstmt.setFetchSize(500);

            if(!run_type.equals("smeinvest") && !run_type.equals("regenerate")){pstm2=connection.prepareStatement(updateStatement);} //CREQ-871
            if(run_type.equals("smeinvest")){pstm2=connection.prepareStatement(updateStatementSME);}  //CREQ-871
			if(run_type.equals("regenerate")){pstm2=connection.prepareStatement(updateStatementREG);} //CPRD-14680 Andreea
			
            if(run_type.equals("regenerate")) {
				pstm3 = connection.prepareStatement(localSqlTrn4);
			} else {
				pstm3 = connection.prepareStatement(localSqlTrn2);
			}
            pstm3.setFetchSize(100);

            if(run_type.equals("adhoc")){
                pstmtUpdateAdhoc=connection.prepareStatement("update " + schemaName + ".STTM_CUST_STMT_CUSTOM t set stmt_status='D',status='P' where t.status = 'W' AND t.auth_stat ='A' and t.record_stat = 'O' and t.print_mode='I'" +
                        " and cust_ac_no=?");
            }

            //statement
            String ACCOUNT_NUMBER=null;
            String OUTPUTFILE=null;
            String START_DATE=null;
            String END_DATE=null;
            String STMT_NUMBER=null;
            String cust_branch=null;
            String initial_balance=null;
            String final_balance=null;
            String stmt_reason=null;
            String xmlProductName=null;
            String xmlCustomerIBAN=null;
            String xmlCurrency=null;
            String xmlStmt_del_method=null;
            String xmlStatement_frequency=null;
            String total_cr=null;
            String total_dr=null;
            String acc_designation=null;
            String xmlInt_rate=null;
            String xmlCharge_account=null;
            String xmlaccrued_interest=null;
            String customer_no=null;
            String account_status=null;

            //todo new
            String xmlCustomer_ADDRESS_LINE1="";
            String xmlCustomer_ADDRESS_LINE2="";
            String xmlCustomer_ADDRESS_LINE3="";
            String xmlCustomer_ADDRESS_LINE4="";
            String xmlPostal_Code="";
            String xmlCustomer_Country="";
            String xmlBankBranch="";
            String xmlAc_desc="";

            //tranzactii
            String trn_date=null;
            String trn_exch_rate=null;
            String trn_desc=null;
            String incr_decr_flag=null;
            String trn_amount=null;
            String trn_event_code=null;
            String trn_event_desc=null;
            String trn_ref_no=null;
            String event_seq_no=null;
            String branch_code=null;
            //String amount_tag=null;

            String value_date=null;

            //String dr_acc_role=null;
            //String cr_acc_role=null;

            String rnog_trn_component_type=null;

            String balanta_curenta=null;

            long stmt_id=0;

            int NrTranzactii=0;
            int xmlIndentNumber=1;
            //double sold=0;

            //while 3
            String amount=null;
            String component_desc=null;

            int j=0;
            //rs.setFetchSize(500);
            //using 250* RAM PER ROW at a given time, daca sunt 1000 de randuri face 4 drumuri la baza de date, stocheaza 250 in ram, in memorie
            //rows are fetched from local when .next()
            //fetch size e un hint
            while(rs.next()) {
                j++;

                stmt_id=rs.getLong("lnst_id");
                ACCOUNT_NUMBER=rs.getString("account_number");
                OUTPUTFILE=rs.getString("lnst_file_name");
                START_DATE=rs.getString("date_from");
                END_DATE=rs.getString("date_to");
                STMT_NUMBER=rs.getString("lnst_stmt_number");
                cust_branch=rs.getString("branch_code");
                initial_balance=rs.getString("initial_balance");
                final_balance=rs.getString("final_balance");
                stmt_reason=rs.getString("lnst_stmt_reason");
                xmlProductName=rs.getString("product_category"); // modificat 11.11.2019 pentru CUAT-2475 --product_description");
                xmlProductName=REPORT_UTILS.replaceCharacter(xmlProductName); //inlocuiesc caractere speciale
                xmlCustomerIBAN=rs.getString("iban_ac_no");
                xmlCurrency=rs.getString("ccy");
                xmlStmt_del_method=rs.getString("stmt_del_method");
                xmlStatement_frequency=rs.getString("statement_frequency");
                total_cr=rs.getString("total_cr");
                total_dr=rs.getString("total_dr");
                acc_designation=rs.getString("account_designation");
                acc_designation=REPORT_UTILS.replaceCharacter(acc_designation); //inlocuiesc caractere speciale
                xmlInt_rate=rs.getString("INT_RATE");
                xmlCharge_account=rs.getString("charge_account");
                xmlaccrued_interest=rs.getString("accrued_interest");
                customer_no=rs.getString("customer_id");
                account_status=rs.getString("account_status");
                idProcessAdhoc=rs.getLong("lnst_process");//id process adhoc

                //todo new
                xmlCustomer_ADDRESS_LINE1=rs.getString("address1");
                xmlCustomer_ADDRESS_LINE1=REPORT_UTILS.replaceCharacter(xmlCustomer_ADDRESS_LINE1); //inlocuiesc caractere speciale
                xmlCustomer_ADDRESS_LINE2=rs.getString("address2");
                xmlCustomer_ADDRESS_LINE2=REPORT_UTILS.replaceCharacter(xmlCustomer_ADDRESS_LINE2); //inlocuiesc caractere speciale
                xmlCustomer_ADDRESS_LINE3=rs.getString("address3");
                xmlCustomer_ADDRESS_LINE3=REPORT_UTILS.replaceCharacter(xmlCustomer_ADDRESS_LINE3); //inlocuiesc caractere speciale
                xmlCustomer_ADDRESS_LINE4=rs.getString("address4");
                xmlCustomer_ADDRESS_LINE4=REPORT_UTILS.replaceCharacter(xmlCustomer_ADDRESS_LINE4); //inlocuiesc caractere speciale
                xmlCustomer_Country=rs.getString("country_desc");
                xmlCustomer_Country=REPORT_UTILS.replaceCharacter(xmlCustomer_Country); //inlocuiesc caractere speciale
                xmlPostal_Code=rs.getString("postal_code");
                xmlBankBranch=rs.getString("branch_name");
                xmlBankBranch=REPORT_UTILS.replaceCharacter(xmlBankBranch); //inlocuiesc caractere speciale
                xmlAc_desc=rs.getString("ac_desc");
                xmlAc_desc=REPORT_UTILS.replaceCharacter(xmlAc_desc); //inlocuiesc caractere speciale

                if(ACCOUNT_NUMBER==null) ACCOUNT_NUMBER="";
                if(OUTPUTFILE==null) OUTPUTFILE="";
                if(START_DATE==null) START_DATE="";
                if(END_DATE==null) END_DATE="";
                if(STMT_NUMBER==null) STMT_NUMBER="";
                if(cust_branch==null) cust_branch="";
                if(initial_balance==null) initial_balance="0.00";
                if(final_balance==null) final_balance="0.00";
                if(stmt_reason==null) stmt_reason="";
                if(xmlProductName==null)xmlProductName="";
                if(xmlCustomerIBAN==null)xmlCustomerIBAN="";
                if(xmlCurrency==null)xmlCurrency="";
                if(xmlStmt_del_method==null) xmlStmt_del_method="";
                if(xmlStatement_frequency==null)xmlStatement_frequency="";
                if(total_cr==null)total_cr="0.00";
                if(total_dr==null)total_dr="0.00";
                if(acc_designation==null)acc_designation="";
                if(xmlCharge_account==null)xmlCharge_account="";
                if(xmlInt_rate==null)xmlInt_rate="0.00";
                if(xmlaccrued_interest==null)xmlaccrued_interest="0.00";
                if(customer_no==null)customer_no="";
                if (xmlCustomer_ADDRESS_LINE1==null) xmlCustomer_ADDRESS_LINE1="";
                if (xmlCustomer_ADDRESS_LINE2==null) xmlCustomer_ADDRESS_LINE2="";
                if (xmlCustomer_ADDRESS_LINE3==null) xmlCustomer_ADDRESS_LINE3="";
                if (xmlCustomer_ADDRESS_LINE4==null) xmlCustomer_ADDRESS_LINE4="";
                if (xmlCustomer_Country==null) xmlCustomer_Country="";
                if (xmlPostal_Code==null) xmlPostal_Code="";
                if (xmlAc_desc==null) xmlAc_desc="";
                if(xmlBankBranch==null)xmlBankBranch="";
                if (account_status==null) account_status="";

                ///*//todo update statement
            /*stmt1=connection.createStatement();
            stmt1.executeUpdate("update bv_loan_statements a set a.lnst_status=2 where account_number='"+ACCOUNT_NUMBER +"' and lnst_file_name='"+OUTPUTFILE+"'");
            connection.commit();
            stmt1.close();*/
                pstm2.setInt(1,2);//UPDATE PE STATEMENT
                pstm2.setLong(2,stmt_id);
                //pstm2.setString(3,OUTPUTFILE);
                pstm2.addBatch();

                //*/
				if (run_type.equals("regenerate"))
				{
					if (OUTPUTFILE.contains("/")) 
					{
					OUTPUTFILE = OUTPUTFILE.substring(OUTPUTFILE.lastIndexOf("/") + 1);
					}
				}
			
                File outputFile = new File(xml_output +"/"+ OUTPUTFILE);//todo creaza new file (un fisier per cont)
                ProgressReporter.generationFileStart(OUTPUTFILE, xml_output, ACCOUNT_NUMBER, j - 1, totalLoanStatements);
                try (BufferedWriter fw = new BufferedWriter(new FileWriter(outputFile), 65536)) {

                datacurenta= REPORT_UTILS.formatdata();
                line="Info: Statement for  " + ACCOUNT_NUMBER+" from "+ START_DATE +" to "+ END_DATE+" STMT_NUMBER "+STMT_NUMBER+". " + datacurenta+newLine;
                pwLog.write(line);
                pwLog.flush();

                fw.write(String.format("<?xml version=\"1.0\" encoding=\"UTF-8\" standalone=\"no\"?>\r\n"));
                fw.write(String.format("<Statements>\r\n"));
                fw.write(String.format("<Statement>\r\n"));
                fw.write(String.format("\t<Header>\r\n"));
                fw.write(String.format("\t</Header>\r\n"));
                fw.write(String.format("\t<Body>\r\n"));
                fw.write(String.format("\t\t<BankLogo>bovlogo.jpg</BankLogo>\r\n"));
                fw.write(String.format("\t\t<BankAddress>\r\n"));
                Set<String> chei = adresa.keySet();
                for (String i : chei) {
                    fw.write(String.format("\t\t\t<%s>%s</%s>\r\n", i, REPORT_UTILS.replaceCharacter(adresa.get(i)), i)); //Bank Address
                }
                fw.write(String.format("\t\t</BankAddress>\r\n"));
                fw.write(String.format("\t\t<BankRegNo>C 2833</BankRegNo>\r\n"));
                fw.write(String.format("\t\t<BankBIC>%s</BankBIC>\r\n",xmlBankBIC)); //,xmlBankBIC));
                fw.write(String.format("\t\t<StatementTitle>LOAN STATEMENT</StatementTitle>\r\n"));
                fw.write(String.format("\t\t<ProductName>%s</ProductName>\r\n",xmlProductName));
                fw.write(String.format("\t\t<StatementPeriod>FROM %s TO %s</StatementPeriod>\r\n",START_DATE, END_DATE));
                fw.write(String.format("\t\t<StatementRef>%s</StatementRef>\r\n",STMT_NUMBER));
                fw.write(String.format("\t\t<StatementGenerationReason>%s</StatementGenerationReason>\r\n", stmt_reason));

                fw.write(String.format("\t\t<CustomerName>%s</CustomerName>\r\n", xmlAc_desc));
                fw.write(String.format("\t\t<AccountDesignation>%s</AccountDesignation>\r\n",acc_designation));
                fw.write(String.format("\t\t<CustomerAddress>\r\n"));
                fw.write(String.format("\t\t\t<ADDRESS_LINE1>%s</ADDRESS_LINE1>\r\n", xmlCustomer_ADDRESS_LINE1));
                fw.write(String.format("\t\t\t<ADDRESS_LINE2>%s</ADDRESS_LINE2>\r\n", xmlCustomer_ADDRESS_LINE2));
                fw.write(String.format("\t\t\t<ADDRESS_LINE3>%s</ADDRESS_LINE3>\r\n", xmlCustomer_ADDRESS_LINE3));
                fw.write(String.format("\t\t\t<ADDRESS_LINE4>%s</ADDRESS_LINE4>\r\n", xmlCustomer_ADDRESS_LINE4));
                fw.write(String.format("\t\t\t<POST_CODE>%s</POST_CODE>\r\n", xmlPostal_Code));
                fw.write(String.format("\t\t\t<Country>%s</Country>\r\n", xmlCustomer_Country));
                fw.write(String.format("\t\t</CustomerAddress>\r\n"));
                fw.write(String.format("\t\t<BranchReturnCode>RTN %s</BranchReturnCode>\r\n",cust_branch));
                fw.write(String.format("\t\t<CustomerAccountNumber>%s</CustomerAccountNumber>\r\n",  ACCOUNT_NUMBER));
                fw.write(String.format("\t\t<SettlementAccountNumber>%s</SettlementAccountNumber>\r\n",xmlCharge_account));
                fw.write(String.format("\t\t<CustomerIBAN>%s</CustomerIBAN>\r\n", xmlCustomerIBAN));

                fw.write(String.format("\t\t<BankBranch>%s</BankBranch>\r\n", xmlBankBranch));
                fw.write(String.format("\t\t<AccountStatus>%s</AccountStatus>\r\n",account_status));
                fw.write(String.format("\t\t<Currency>%s</Currency>\r\n", xmlCurrency));
                //sold=Double.valueOf(initial_balance);
                balanta_curenta=initial_balance; //adaugat 03.07.2020 pentru CPRD-751 -> initializez/resetez balanta curenta
                fw.write(String.format("\t\t<PreviousBalance>%s</PreviousBalance>\r\n",initial_balance)); //modificat 19.06.2020 ---format_sold.format(sold).replaceAll("^-(?=0(\\.0*)?$)", "")));
                fw.write(String.format("\t\t<ReminderInfo>ReminderInfo.doc</ReminderInfo>\r\n"));
                fw.write(String.format("\t\t<DirectMarketing></DirectMarketing>\r\n"));
                fw.write(String.format("\t\t<StatementDeliveryMethod>%s</StatementDeliveryMethod>\r\n",xmlStmt_del_method));
                fw.write(String.format("\t\t<StatementFrequency>%s</StatementFrequency>\r\n",xmlStatement_frequency));
                fw.write(String.format("\t\t<InterestRate>%s</InterestRate>\r\n",xmlInt_rate));
                fw.write(String.format("\t\t<InterestAccrued>%s</InterestAccrued>\r\n",xmlaccrued_interest));

                //todo write transactions
                fw.write(String.format("\t\t<TransactionsList>\r\n"));
                // Previous balance
                fw.write(String.format("\t\t\t<Transaction>\r\n"));
                fw.write(String.format("\t\t\t\t<TransactionRefNo></TransactionRefNo>\r\n"));
                fw.write(String.format("\t\t\t\t<TransactionDate>%s</TransactionDate>\r\n",START_DATE));
                fw.write(String.format("\t\t\t\t<EventCode></EventCode>\r\n"));
                fw.write(String.format("\t\t\t\t<EventDescription></EventDescription>\r\n"));
                fw.write(String.format("\t\t\t\t<TransactionAmount></TransactionAmount>\r\n"));
                fw.write(String.format("\t\t\t\t<TransactionType></TransactionType>\r\n"));
                fw.write(String.format("\t\t\t\t<TransactionDescription>Previous balance</TransactionDescription>\r\n"));
                fw.write(String.format("\t\t\t\t<Interest></Interest>\r\n"));
                fw.write(String.format("\t\t\t\t<Capital></Capital>\r\n"));
                fw.write(String.format("\t\t\t\t<BalanceIn>%s</BalanceIn>\r\n",initial_balance)); //modificat 19.06.2020 ---format_sold.format(sold).replaceAll("^-(?=0(\\.0*)?$)", "")));
                fw.write(String.format("\t\t\t\t<IndentNumber>1</IndentNumber>\r\n"));
                fw.write(String.format("\t\t\t</Transaction>\r\n"));

                NrTranzactii=0;
                trn_date=null; //resetez pt fiecare extras, sa nu ramana de la extrasul anterior
				if(run_type.equals("regenerate")) {
					pstmt.setLong(1, stmt_id);
				} else {
					pstmt.setString(1, ACCOUNT_NUMBER);
				}//todo prepared statement //modificat andreea
                rs1=pstmt.executeQuery();
                //rs1.setFetchSize(500);
                while(rs1.next()) {
                    trn_date=rs1.getString("trn_dt");//execution_date");//value_dt
                    trn_exch_rate=rs1.getString("exch_rt");
                    trn_desc=rs1.getString("trn_desc"); //amount_tag");
                    trn_desc=REPORT_UTILS.replaceCharacter(trn_desc); //inlocuiesc caractere speciale
                    incr_decr_flag=rs1.getString("incr_decr_flag");
                    trn_amount=rs1.getString("trn_amt");
                    trn_event_code=rs1.getString("event_code");
                    trn_event_desc=rs1.getString("event_desc");
                    trn_ref_no=rs1.getString("trn_ref_no");//trn_code"); //event_entry_sr_no");
                    event_seq_no=rs1.getString("event_seq_no");
                    branch_code=rs1.getString("branch_code");
                    value_date=rs1.getString("value_date");

                    rnog_trn_component_type=rs1.getString("rnog_trn_component_type");
                    balanta_curenta=rs1.getString("balanta_curenta");

                    if(trn_date==null)trn_date="";
                    if(trn_exch_rate==null)trn_exch_rate="1";
                    if(trn_desc==null)trn_desc="";
                    if(incr_decr_flag==null)incr_decr_flag="";
                    if(trn_amount==null)trn_amount="0.00";
                    if(trn_event_code==null)trn_event_code="";
                    if(trn_event_desc==null)trn_event_desc="";
                    if(trn_ref_no==null) trn_ref_no="";
                    if(event_seq_no==null) event_seq_no="";
                    if(branch_code==null)branch_code="";
                    if(value_date==null)value_date="";
                    if(rnog_trn_component_type==null)rnog_trn_component_type="";
                    if(balanta_curenta==null)balanta_curenta="0.00";

                    xmlIndentNumber=1;
                    fw.write(String.format("\t\t\t<Transaction>\r\n"));
                    fw.write(String.format("\t\t\t\t<TransactionRefNo>%s - %s</TransactionRefNo>\r\n",trn_ref_no,event_seq_no));
                    fw.write(String.format("\t\t\t\t<TransactionDate>%s</TransactionDate>\r\n",trn_date));
                    fw.write(String.format("\t\t\t\t<EventCode>%s</EventCode>\r\n",trn_event_code));
                    fw.write(String.format("\t\t\t\t<EventDescription>%s</EventDescription>\r\n",trn_event_desc));
                    fw.write(String.format("\t\t\t\t<TransactionAmount>%s</TransactionAmount>\r\n",trn_amount));
                    if(trn_exch_rate.compareTo("1")==0 || trn_exch_rate.compareTo("1.0000")==0 ) {} //if exch_rate=1 then not show the tag
                    else { //else show the tag
                        fw.write(String.format("\t\t\t\t<ExchangeRate>%s</ExchangeRate>\r\n",trn_exch_rate  ));
                    }
                    if(incr_decr_flag.compareTo("D")==0) {
                        fw.write(String.format("\t\t\t\t<TransactionType>Deposits</TransactionType>\r\n"));
                    }
                    else {
                        fw.write(String.format("\t\t\t\t<TransactionType>Withdrawals</TransactionType>\r\n"));
                    }
                    fw.write(String.format("\t\t\t\t<TransactionDescription>%s</TransactionDescription>\r\n",trn_desc));
					if(run_type.equals("regenerate")) {
                    pstm3.setLong(1,stmt_id); //modificat andreea
                    //pstm3.setString(2,branch_code); // --modificat 07.02.2020
                    pstm3.setString(2,trn_event_code);
                    pstm3.setString(3,value_date); //trn_date);
                    pstm3.setString(4,event_seq_no);
                    pstm3.setString(5,rnog_trn_component_type); //adaugat 08.04.2020 pentru CPRD-1314
					} 
					else {
				    pstm3.setString(1,ACCOUNT_NUMBER); //modificat andreea
                    //pstm3.setString(2,branch_code); // --modificat 07.02.2020
                    pstm3.setString(2,trn_event_code);
                    pstm3.setString(3,value_date); //trn_date);
                    pstm3.setString(4,event_seq_no);
                    pstm3.setString(5,rnog_trn_component_type); 
					}
                    rs2 = pstm3.executeQuery();
                    while(rs2.next()){
                        amount=rs2.getString("trn_amount");
                        component_desc=rs2.getString("component_desc");
                        //dr_acc_role=rs2.getString("dr_acc_role");
                        //cr_acc_role=rs2.getString("cr_acc_role");
                        //amount_tag=rs2.getString("amount_tag");

                        if(amount==null)amount="0.00";
                        if(component_desc==null)component_desc="";

                        fw.write(String.format("\t\t\t\t<%s>%s</%s>\r\n",component_desc,format_sold.format(Double.valueOf(amount)),component_desc));
						/*
                        if((component_desc.compareTo("Capital")==0 && !trn_event_code.equals("RNOG")&& !trn_event_code.equals("REVV"))||trn_event_code.equals("REOP")){ //modificat 23.03.2020 pentru CPRD-1314  --+mod.30.03.2020 CPRD-1314 (am modificat comp_desc)
                            /*if(incr_decr_flag.compareTo("D")==0) {
                                sold=sold+Double.valueOf(amount);
                            }
                            else {
                                sold=sold-Double.valueOf(amount);
                            }* /
                            if(dr_acc_role.equals("LOAN_ACCOUNT")){
                                sold=sold-Double.valueOf(amount);
                            }
                            if(cr_acc_role.equals("LOAN_ACCOUNT")){
                                sold=sold+Double.valueOf(amount);
                            }
                        }
                        /*if(amount_tag.contains("RNOG")){ ///----modificat 18.03.2020 pentru CPRD-1314
                            sold=sold-Double.valueOf(amount);
                        }* /
						if (trn_event_code.equals("RNOG") && (amount_tag.equals("PRINCIPAL_LIQD") || amount_tag.equals("PRINCIPAL_WAVD") )) {
							sold=sold + Double.valueOf(amount);
						}
						if (trn_event_code.equals("RNOG") && (amount_tag.equals("PEN_PRIN_CAP") || amount_tag.equals("MAIN_INT_CAP") )) {
							sold=sold - Double.valueOf(amount);
						}
						if (trn_event_code.equals("REVV") && (amount_tag.equals("PRINCIPAL_LIQD") || amount_tag.equals("PRINCIPAL_WAVD") )) { //adaugat 08.04.2020 pentru CPRD-1314
							sold=sold - Double.valueOf(amount); //Increase Balance --> sold negativ => -10 => -11 => -1
						}
						if (trn_event_code.equals("REVV") && amount_tag.equals("PRINCIPAL_INCR")) { //adaugat 08.04.2020 pentru CPRD-1314 //soldul e negativ
							//sold=sold + Double.valueOf(amount); //Decrease Balance ---sold negativ: -10 => -9 => +1
							if(dr_acc_role.equals("LOAN_ACCOUNT")){
                                sold=sold-Double.valueOf(amount);
                            }
                            if(cr_acc_role.equals("LOAN_ACCOUNT")){
                                sold=sold+Double.valueOf(amount);
                            }
						}*/
                    }
                    rs2.close();

                    fw.write(String.format("\t\t\t\t<BalanceIn>%s</BalanceIn>\r\n",balanta_curenta)); //modificat 19.06.2020 ---format_sold.format(sold).replaceAll("^-(?=0(\\.0*)?$)", "")));
                    fw.write(String.format("\t\t\t\t<IndentNumber>%d</IndentNumber>\r\n",xmlIndentNumber));
                    fw.write(String.format("\t\t\t</Transaction>\r\n"));
                    NrTranzactii++;
                }
                rs1.close();

                if(trn_date==null)trn_date=END_DATE;
                if(!stmt_reason.equals("Account Closed"))trn_date=END_DATE; //adaugat 13.07.2020 pentru CPRD-751
                fw.write(String.format("\t\t\t<Transaction>\r\n"));
                fw.write(String.format("\t\t\t\t<TransactionRefNo></TransactionRefNo>\r\n"));
                fw.write(String.format("\t\t\t\t<TransactionDate>%s</TransactionDate>\r\n",trn_date));//END_DATE
                fw.write(String.format("\t\t\t\t<EventCode></EventCode>\r\n"));
                fw.write(String.format("\t\t\t\t<EventDescription></EventDescription>\r\n"));
                fw.write(String.format("\t\t\t\t<TransactionAmount></TransactionAmount>\r\n"));
                fw.write(String.format("\t\t\t\t<TransactionType></TransactionType>\r\n"));
                fw.write(String.format("\t\t\t\t<TransactionDescription>Closing balance</TransactionDescription>\r\n"));
                fw.write(String.format("\t\t\t\t<Interest></Interest>\r\n"));
                fw.write(String.format("\t\t\t\t<Capital></Capital>\r\n"));
                fw.write(String.format("\t\t\t\t<BalanceIn>%s</BalanceIn>\r\n",balanta_curenta)); //modificat 19.06.2020 ---format_sold.format(sold).replaceAll("^-(?=0(\\.0*)?$)", "")));
                fw.write(String.format("\t\t\t\t<IndentNumber>1</IndentNumber>\r\n"));
                fw.write(String.format("\t\t\t</Transaction>\r\n"));
                fw.write(String.format("\t\t</TransactionsList>\r\n"));

                fw.write(String.format("\t\t<TotalWithdrawals>%s</TotalWithdrawals>\r\n",total_dr));
                fw.write(String.format("\t\t<TotalDeposits>%s</TotalDeposits>\r\n",total_cr));

                fw.write(String.format("\t\t<ClosingBalance>%s</ClosingBalance>\r\n",final_balance));
                fw.write(String.format("\t\t<TermsAndConditionsInMaltese>Terms and Conditions in Maltese.doc</TermsAndConditionsInMaltese>\r\n"));
                fw.write(String.format("\t\t<TermsAndConditionsInEnglish>Terms and Conditions in English.doc</TermsAndConditionsInEnglish>\r\n"));
                fw.write(String.format("\t\t<TotalTransactionNumber>%d</TotalTransactionNumber>\r\n",NrTranzactii));
                fw.write(String.format("\t</Body>\r\n"));
                fw.write(String.format("</Statement>\r\n"));
                fw.write(String.format("</Statements>\r\n"));
                }

                ///*
                /*stmt1=connection.createStatement();
                stmt1.executeUpdate("update bv_loan_statements a set a.lnst_status=3 where account_number='"+ACCOUNT_NUMBER+"' and lnst_file_name='"+OUTPUTFILE+"'");
                connection.commit();
                stmt1.close();*/
                //*/
                pstm2.setInt(1,3);
                pstm2.setLong(2,stmt_id);
                //pstm2.setString(3,OUTPUTFILE);
                pstm2.addBatch();

                if (j % 1000 == 0 ) {
                    pstm2.executeBatch(); // Execute every 1000 items.
                    connection.commit();
                }

                if (run_type.equals("adhoc")) {//todo UPDATE PROCESS ADHOC
                    //todo update proces finalizat
                    //todo pentru Adhoc fa update pe procese ca finalizat UPDATE PE PROCESU ALA
                    //todo update status proces pidProcess
                    pstmtUpdateAdhoc.setString(1,ACCOUNT_NUMBER);//face status p
                    pstmtUpdateAdhoc.executeUpdate();
                    REPORT_UTILS.updateProcessStatus(idProcessAdhoc, 10, 0,null, connection);//todo update process status, fara eroare
                }

                datacurenta = REPORT_UTILS.formatdata();
                line = "Info: XML file generation finished: " + OUTPUTFILE + " Tranzactions:" + NrTranzactii + " " + datacurenta + newLine;
                pwLog.write(line);
                pwLog.flush();
                ProgressReporter.generationFileDone(OUTPUTFILE, xml_output, ACCOUNT_NUMBER, NrTranzactii,
                        outputFile.exists() ? outputFile.length() : -1L, j, totalLoanStatements);

                idProcessAdhoc=-1;

            }//todo end of big while
            ProgressReporter.generationPhaseDone(j, totalLoanStatements);
            pstm2.executeBatch();//executa ce a mai ramas in batch
            connection.commit();
            rs.close();
            stmt.close();
            pstmt.close();
            pstm3.close();
            pstm2.close();

            if(run_type.equals("adhoc")){
                pstmtUpdateAdhoc.close();
            }

            if(!run_type.equals("smeinvest") && !run_type.equals("regenerate")){  //CREQ-871 sa nu am charges //CPRD-14680 Andreea
                //Call function insert_loan_in_charges
                //todo LA FINAL INSERT PT CHARGES
                ProgressReporter.finalizingPhase("Calling insert_loan_in_charges");
                datacurenta = REPORT_UTILS.formatdata();
                line = "Info: Call function insert_loan_in_charges " + datacurenta + newLine;
                pwLog.write(line);
                pwLog.flush();

                String query = "begin ? := insert_loan_in_charges(?); end;";
                opstmt = (OracleCallableStatement) connection.prepareCall(query);
                opstmt.registerOutParameter(1, OracleTypes.VARCHAR);
                opstmt.setString(2, "admin");//
                opstmt.executeUpdate();
                String rsp = opstmt.getString(1);
                opstmt.close();

                if ("OK".equals(rsp)) {
                    datacurenta = REPORT_UTILS.formatdata();
                    line = "Info: The statement generated is charge " + datacurenta + newLine;
                    pwLog.write(line);
                    pwLog.flush();
                } else {
                    datacurenta = REPORT_UTILS.formatdata();
                    line = "Error: In insert_loan_in_charges " + rsp + " " + datacurenta + newLine;
                    pwLog.write(line);
                    pwLog.flush();
                }
            }
            datacurenta= REPORT_UTILS.formatdata();
            line="Info: Done "+datacurenta+newLine;
            pwLog.write(line);
            pwLog.flush();
            pwLog.close();
            if(!run_type.equals("adhoc") && !run_type.equals("regenerate")){ //CREQ-871 //CPRD-14680 Andreea
                REPORT_UTILS.packageFiles("LOANS",xml_output,"BATCH");
                REPORT_UTILS.updateProcessStatus(p.getId(), 10, 0,null, connection);//todo update process status, fara eroare
            }
            REPORT_UTILS.cleanup(connection,stmt,rs,opstmt);
            System.out.println("Done");
        }
        catch(Exception e)
        {

            datacurenta= REPORT_UTILS.formatdata();
            line="Error: "+datacurenta+newLine;
            pwLog.write(line);
            pwLog.write(REPORT_UTILS.getCustomStackTrace(e));
            pwLog.flush();
            String errMsg=e.getMessage();
            if(run_type.equals("batch")){
                REPORT_UTILS.updateProcessStatus(p.getId(), 10, 1, errMsg, connection);//face functia commit
            }
            if(run_type.equals("adhoc")&&idProcessAdhoc!=-1){
                REPORT_UTILS.updateProcessStatus(idProcessAdhoc, 10, 1, errMsg, connection);//face functia commit
            }
            if(run_type.equals("smeinvest")){ //CREQ-871
                REPORT_UTILS.updateProcessStatus(p.getId(), 10, 1, errMsg, connection);//face functia commit
            }
            if(run_type.equals("regenerate")&&idProcessAdhoc!=-1){ //CPRD-14680 Andreea
                REPORT_UTILS.updateProcessStatus(idProcessAdhoc, 10, 1, errMsg, connection);//face functia commit
            }

            if(pstm2!=null && connection!=null){//todo daca a dat eroare executa ce update-uri au ramas in batch
                try {
                    pstm2.executeBatch();
                    connection.commit();
                } catch (SQLException e1) {
                    datacurenta= REPORT_UTILS.formatdata();
                    line="Error: "+datacurenta+newLine;
                    pwLog.write(line);
                    pwLog.write(REPORT_UTILS.getCustomStackTrace(e1));
                    REPORT_UTILS.cleanup(connection,stmt,rs,opstmt);
                }
            }
            pwLog.close();
            REPORT_UTILS.cleanup(connection,stmt,rs,opstmt);
        }
        finally {
            if (rs != null) { try { rs.close(); } catch (SQLException ignored) {} }
            if (rs1 != null) { try { rs1.close(); } catch (SQLException ignored) {} }
            if (rs2 != null) { try { rs2.close(); } catch (SQLException ignored) {} }
            if (stmt != null) { try { stmt.close(); } catch (SQLException ignored) {} }
            if (stmt1 != null) { try { stmt1.close(); } catch (SQLException ignored) {} }
            if (stmt2 != null) { try { stmt2.close(); } catch (SQLException ignored) {} }
            if (pstmt != null) { try { pstmt.close(); } catch (SQLException ignored) {} }
            if (pstm2 != null) { try { pstm2.close(); } catch (SQLException ignored) {} }
            if (pstm3 != null) { try { pstm3.close(); } catch (SQLException ignored) {} }
            if (pstmtUpdateAdhoc != null) { try { pstmtUpdateAdhoc.close(); } catch (SQLException ignored) {} }
            if (opstmt != null) { try { opstmt.close(); } catch (SQLException ignored) {} }
            if (connection != null) { try { connection.close(); } catch (SQLException ignored) {} }
        }
    }//main
}
