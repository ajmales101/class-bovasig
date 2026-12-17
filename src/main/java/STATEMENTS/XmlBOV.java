package STATEMENTS;
import oracle.jdbc.OracleCallableStatement;

import java.io.*;
import java.sql.*;
import java.net.URL;
import java.text.DateFormat;
import java.text.NumberFormat;
import java.text.SimpleDateFormat;
import java.util.LinkedHashMap;
import java.util.Locale;
import java.util.Properties;
import java.util.Set;

import UTILS.Process;
import UTILS.ProgressReporter;
import UTILS.REPORT_UTILS;
import oracle.jdbc.OracleTypes;

public class XmlBOV {
    /*
        modificat 01.10.2019
        pentru CUAT-608 (am adaugat un tag nou pentru TD: MaturityInstructions)

        modificat 21.10.2019
        am inlocuit caracterele speciale (pentru CUAT-2066) + am creat o functie noua: REPORT_UTILS.replaceCharacter

		modificat 25.11.2019
		pentru CUAT-1822 -> sa pun xml-urile adhoc pe o cale noua (am creat parametrul ADHOC_STATEMENTS_PATH)
		
		modificat 14.05.2020 
		pentru CPRD-1654 -> sa faca un log pentru adhoc pe zi
		
		modificat 06.08.2020 
		pentru CPRD-2170 -> apelez pachetul o singura data pt adhoc si se ruleaza pt toate conturile
		
		modificat 5.7.2021
		pentru CREQ-541 -> Whenever a statement exceeds X transactions then the statement XML is to be generated in a separate folder and not batched together with the other statements.
    
		modificat 06.04.2022
		pentru CREQ-639 -> am afisat DR_INTRT_FINAL cu toate zecimalele.
		
		changed 15.04.2025
		CPRD-9637 -> improvment in aggregation process. 
					-changed the name of each file (added LOCAL/FOREIGN)
					-created a sh script to concatenate all statements into files with 2000 statements
					-call the sh script instead of old concatenation
		-there were 2 jiras (CPRD-6756, CPRD-9637) with Timer expired error where we made changes to the class, but that class was not deployed on PROD
		-added a new line in log file with latest date when the java class was changed
		It is necessary to change that line in log file whenever this class will be changed!!!
	*/
    //todo locatie in care scrie fisiere
    private  static final String sPathDev = "select pr_valoare2_EN from bv_parametrii where pr_nume='XML_OUTPUT_DIR' and pr_valoare1_en='dev'";
    private  static final String sPathUat = "select pr_valoare2_EN from bv_parametrii where pr_nume='XML_OUTPUT_DIR' and pr_valoare1_en='uat'";
    private  static final String sPathProd = "select pr_valoare2_EN from bv_parametrii where pr_nume='XML_OUTPUT_DIR' and pr_valoare1_en='prod'";

    private  static final String adhoc_PathDev = "select pr_valoare2_EN from bv_parametrii where pr_nume='ADHOC_STATEMENTS_PATH' and pr_valoare1_en='dev'";
    private  static final String adhoc_PathUat = "select pr_valoare2_EN from bv_parametrii where pr_nume='ADHOC_STATEMENTS_PATH' and pr_valoare1_en='uat'";
    private  static final String adhoc_PathProd = "select pr_valoare2_EN from bv_parametrii where pr_nume='ADHOC_STATEMENTS_PATH' and pr_valoare1_en='prod'";

    public static String sql="select \n" +
            " s.bv_account_number\n" +
            ", s.bv_id\n" +
            //", s.bv_file_name\n" + // changed on 15.04.2025 for CPRD-9637
            ", substr(s.bv_file_name, 1,instr(s.bv_file_name,'/',1)+11)||case when upper(trim(s.country_desc))='MALTA' then 'LOCAL_' else 'FOREIGN_' end ||substr(s.bv_file_name, instr(s.bv_file_name,'/',1)+12) bv_file_name \n" +
            ", to_char(s.bv_date_from,'dd.mm.yyyy') date_from\n" +
            ", to_char(s.bv_date_to,'dd.mm.yyyy') date_to\n" +
            ", s.bv_stmt_number\n" +
            ", s.bv_branch\n" +
            ", trim(to_char(s.BV_INITIAL_BALANCE,'99999999999999990.99')) as BV_INITIAL_BALANCE\n" +
            ", trim(to_char(s.BV_FINAL_BALANCE,'99,999,999,999,999,990.99')) as BV_FINAL_BALANCE\n" +
            ", s.bv_stmt_reason\n" +
            ", s.bv_ac_desc\n" +
            ", s.bv_account_class\n" +
            ", s.direct_marketing_opt_out\n" +
            ", s.dep_sch_non_eligible\n" +
            ", s.DEDUCT_FINAL_WITHOLDING_TAX\n" +
            //", trim(to_char(nvl(s.DR_INTRT_FINAL,0.00),'99,999,999,999,999,990.99')) as DR_INTRT_FINAL\n" +
			", trim(rtrim(to_char(s.DR_INTRT_FINAL, 'FM999,999,999,999,990.9999999999'), '.')) as DR_INTRT_FINAL \n" + //modificat 06.04.2022 - pentru CREQ-639
            ", trim(to_char(nvl(s.DR_INTRT_ADDXS_FINAL,0.00),'99,999,999,999,999,990.99')) as DR_INTRT_ADDXS_FINAL\n" +
            ", s.OVERDRAFT_FACILITY\n" +
            ", s.DR_INTRT_FLAG \n" +
            ", trim(to_char(s.total_cr,'99,999,999,999,999,990.99')) as total_cr\n" +
            ", trim(to_char(s.total_dr,'99,999,999,999,999,990.99')) as total_dr \n" +
            ", s.DR_INTRT_ADDXS_FLAG\n" +
            ", s.STMT_DEL_METHOD\n" +
            ", trim(to_char(s.CHARGES_INCURRED,'99,999,999,999,999,990.99')) as CHARGES_INCURRED \n" +
            ", to_char(s.TD_START_DATE, 'dd.mm.yyyy') as TD_START_DATE\n" +
            ", to_char(s.TD_MATURITY_DATE,'dd.mm.yyyy') as td_maturity\n" +
            ", s.TD_TERM_PERIOD\n" +
            //", trim(to_char(nvl(s.TD_CR_INTEREST_RATE,0.00),'99,999,999,999,999,990.99')) as td_cr_int_rate\n" +
            //modificat pentru CUAT-608 -> daca suntn 3 zecimale, atunci afisez 3, altfel cate sunt
            ", case when substr(to_char(nvl(s.TD_CR_INTEREST_RATE,0.00)),1,1)='.' then '0'||nvl(s.TD_CR_INTEREST_RATE,0.00) else to_char(nvl(s.TD_CR_INTEREST_RATE,0.00)) end as td_cr_int_rate\n" +
            ", s.TD_CAPITAL_DISP_INSTR\n" +
            ", s.TD_INTEREST_DISP_INSTR\n" +
            ", s.bv_account_type\n" +
            ", s.stmt_of_fees_req\n" +
            ", s.cust_no \n" +
            ", s.iban_ac_no\n" +
            ", s.ccy  \n" +
            ",s.customer_type\n" +
            ",s.address1\n" +
            ",s.address2\n" +
            ",s.address3\n" +
            ",s.address4\n" +
            ",s.country_desc\n" +
            ",s.postal_code\n" +
            ",s.branch_name\n" +
            ",s.bv_process \n" +
            ", trim(to_char(s.interest_earned,'99,999,999,999,999,990.99')) as interest_earned\n" +
            ", trim(to_char(s.interest_incurred,'99,999,999,999,999,990.99')) as interest_incurred \n" +
            ",t.module \n" +
            ", t.trn_ref_no \n" +
            ", t.ac_entry_sr_no \n" +
            ", t.ac_ccy, t.trn_code \n" +
            ", to_char(t.trn_dt,'dd.mm.yyyy') trn_dt\n" +
            ", to_char(t.value_dt,'dd.mm.yyyy') value_dt \n" +
            ", trim(to_char(nvl(t.fcy_amount,t.lcy_amount),'99999999999990.99')) as fcy_amount \n" +//nvl(t.fcy_amount,0)
            ", trim(to_char(t.lcy_amount,'99,999,999,999,990.99')) as lcy_amount\n" +
            ", t.drcr_ind \n" +
            ", t.external_ref_no \n" +
            ", t.txn_acc \n" +
            ", t.txn_ccy \n" +
            ", t.txn_amount \n" +
            ", t.ofs_acc \n" +
            ", t.ofs_ccy \n" +
            ", trim(to_char(t.ofs_amount,'99,999,999,999,990.99')) as ofs_amount\n" +
            ", t.exch_rate \n" +
            ", t.narrative \n" +
            ", t.trn_desc\n" +
            ", t.final_details1\n" +
            ", t.final_details2 \n" +
            ", t.final_details3\n" +
            ", t.final_details4 \n" +
            ", t.final_details5 \n" +
            ", t.final_details6 \n" +
            ", t.final_details7 \n" +
            ", t.final_details8 \n" +
            ", t.created_by \n" +
            ", t.date_created \n" +
            ", t.cheque_number \n" +
            ", t.account_designation \n" +
            ", t.product_code " +
            " from\n" +
            " bv_statements s left join stg_transactions t on (s.bv_account_number=t.ac_no "+ //and s.bv_branch=t.branch_code " + //modificat 05.02.2020
            " and nvl(t.dont_showin_stmt,'N')='N' and nvl(t.FUTURE_TRN_FLAG,'N')='N')\n" +
            " where s.bv_status=1 \n";
    // " and nvl(t.dont_showin_stmt,'N')='N'\n" + //mutate in on --carmen 03.05.2019
    //" and nvl(t.FUTURE_TRN_FLAG,'N')='N'\n";

    //public static String updateStatement="update bv_statements a set a.bv_status=? where bv_account_number=? and bv_file_name=?";
    //public static String updateStatement="update bv_statements a set a.bv_status=? where bv_id=?";

    private static String newLine = "\r\n";
    private static int pr_type=1;


    public static void main(String[] args){//todo EXEMPLU GSIT batch 145
        //Database stuff
        Connection conn=null;
        Properties properties=null;//properietati conexiune
        Statement stmt=null;
        PreparedStatement pstmt=null;
        //PreparedStatement pstm2=null;
        Statement stmt2=null;
        PreparedStatement pstmtUpdateAdhoc1=null;
        Statement stmt1=null;
        ResultSet rs=null;
        ResultSet rs1=null;
        OracleCallableStatement opstmt=null;

        //Log and other
        String run_type="";//todo un argument al clasei (adhoc,batch)
        String datacurenta = REPORT_UTILS.formatdata();
        String line="";
        PrintWriter pwLog=null;
        String pnumelog="";//todo pt creare log
        String bovasigHome="";

        String xml_output="";//todo locatie in care scrie extrasele xml
        String schemaName="";

        Process p=null;//todo procesul care ruleaza(ASTA LA BATCH)
        String enviroment="";//TEST SAU GSIT
        long processId=-1;//todo poate sa ii dea id proces pentru care s-a rulat pachetul

        //foLOSITE in extras
        LinkedHashMap<String,String> adresa;
        String xmlDirectMarketing2="";
        String xmlDirectMarketing1="";
        String xmlDepCompensationSch2="";
        String xmlDepCompensationSch1="";
        String xmlWitholding_Tax2="";
        String xmlWitholding_Tax1="";
        String xmlBankBIC="";

        NumberFormat format_sold =NumberFormat.getInstance(Locale.US);
        format_sold.setMaximumFractionDigits(2);
        format_sold.setMinimumFractionDigits(2);
        SimpleDateFormat dateFormat = new SimpleDateFormat("yyyyMMdd");
		
		long id_proces_adhoc=-1; //modificat 06.08.2020 pt CPRD-2170 -> avem un singur proces pt toate conturile, la o rulare
		
		//added 15.04.2025 - CPRD-9637
		String scriptPath;
        String category;
        String n = "2000";

        //todo get home path variable
        /*bovasigHome=System.getenv("HOME");
        if(bovasigHome==null){
            System.out.println("ENVIROMENT VARIABLE HOME NOT PRESENT!");
            return;
        }*/
        //XmlBOVASIG_yyyymmdd.log (data curenta->yyyymmdd)
        pnumelog = "/u01/file_exchange/bovasig/XmlOutput/LOGS/" + "XmlBoVASIG_adhoc_" + REPORT_UTILS.codData() + ".log";//REPORT_UTILS.currentDateLogName() + ".log";
        if(args.length>=2){
            enviroment=args[0];//todo GSIT SAU TEST sau DEV
            if(!enviroment.equals("GSIT") && !enviroment.equals("TEST")  && !enviroment.equals("DEV")){
                System.out.println("Enviroment must be GSIT OR TEST or DEV");
                return;
            }
            if(enviroment.equals("GSIT")){
                pnumelog = "/u01/file_exchange/bovasig/XmlOutput/LOGS/" + "XmlBoVASIG_adhoc_" + REPORT_UTILS.codData() + ".log";//REPORT_UTILS.currentDateLogName() + ".log";
            }
            run_type=args[1];//todo batch sau adhoc
            if(!run_type.equals("adhoc") &&!run_type.equals("batch")){
                System.out.println("Runtype must be batch or adhoc");
                return;
            }
            if(run_type.equals("batch")){ //las numele cum era pentru batch --> un fisier pt eod unu pt adhocuri
                pnumelog = "/u01/file_exchange/bovasig/XmlOutput/LOGS/" + "XmlBoVASIG_EOD_" + REPORT_UTILS.currentDateLogName() + ".log";
            }
        }
        else{
            System.out.println("NOT ENOUGHT INPUT ARGUMENTS");
            return;
        }

        //id process poate sa nu dea, ramane -1 si dupaia gaseste clasa unu
        if(args.length>=3){//optional id (ramane -1 , sau ce e dat )
            if(args[2]!=null){
                try {
                    processId = Long.parseLong(args[2]);
                    System.out.println("STARTED XMLBOV PROCESS:"+processId);

                }catch(Exception e){
                    System.out.println("NO PROCESS ID GIVEN TO XMLBOV!");
                }
            }
        }
        else{
            System.out.println("NO PROCESS ID GIVEN XMLBOV");
        }

		//todo creare log  
        try {
            line = "Info: " + "XML BOV started: " + datacurenta + newLine;
			line = line + "Info: " + "The last changes to the java class were made on 15.04.2025 " + datacurenta + newLine;//added 15.04.2025 - CPRD-9637
            File logFile = new File(pnumelog);
            File logDir = logFile.getParentFile();
            if (logDir != null && !logDir.exists()) { //--CPRD-9637
                if (!logDir.mkdirs()) {
                    System.err.println("ERROR: Could not create log directory: " + logDir.getAbsolutePath());
                    return;
                }
            }
            FileWriter fwLog = new FileWriter(logFile, true);
            pwLog = new PrintWriter(fwLog);
			//pwLog.write(line);
            //pwLog.flush();
        } catch (IOException e) {
            e.printStackTrace();
            return;
        }

        //todo citeste asta ca sa se poata conecta
        datacurenta = REPORT_UTILS.formatdata();
        //pwLog.write("Info: Parsing initaplicbovasig.xml " + " " + datacurenta + newLine);
        //pwLog.flush();
        line=line+"Info: Parsing initaplicbovasig.xml " + " " + datacurenta + newLine;
        //todo citire xml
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
            pwLog.write(line + "Error: couldn't parse the initaplicbovasig.xml file " + datacurenta + newLine);
            pwLog.write(REPORT_UTILS.getCustomStackTrace(e));
            pwLog.flush();
            pwLog.close();
            return;
        }

        //todo conexiune db
        datacurenta = REPORT_UTILS.formatdata();
        //pwLog.write("Info: Connecting to database " + " " + datacurenta + newLine);
        //pwLog.flush();
        line=line+"Info: Connecting to database " + " " + datacurenta + newLine;
        try {
            conn = REPORT_UTILS.getDatabaseConnection(properties.get("database").toString(),properties.get("username").toString(),properties.get("password").toString(), properties.get("ip").toString(), properties.get("port").toString());
        } catch (Exception e) {
            datacurenta = REPORT_UTILS.formatdata();
            pwLog.write(line+"Error: Connecting to Oracle database " + datacurenta + newLine);
            pwLog.write(REPORT_UTILS.getCustomStackTrace(e));
            pwLog.flush();
            pwLog.close();
            REPORT_UTILS.cleanup(conn, stmt, rs, opstmt);
            return;
        }

        datacurenta = REPORT_UTILS.formatdata();
        //pwLog.write("Info: Getting File_Path " + " " + datacurenta + newLine);
        //pwLog.flush();
        line=line+"Info: Getting File_Path " + " " + datacurenta + newLine;

        //todo get file path
        try{
            stmt = conn.createStatement();
            if(run_type.equals("batch")) {
                if (properties.get("systemtype").toString().equals("dev")) {
                    rs = stmt.executeQuery(sPathDev);
                } else if (properties.get("systemtype").toString().equals("uat")) {
                    rs = stmt.executeQuery(sPathUat);
                } else if (properties.get("systemtype").toString().equals("prod")) {
                    rs = stmt.executeQuery(sPathProd);
                }
            } else { //sunt pe adhoc
                if (properties.get("systemtype").toString().equals("dev")) {
                    rs = stmt.executeQuery(adhoc_PathDev);
                } else if (properties.get("systemtype").toString().equals("uat")) {
                    rs = stmt.executeQuery(adhoc_PathUat);
                } else if (properties.get("systemtype").toString().equals("prod")) {
                    rs = stmt.executeQuery(adhoc_PathProd);
                }
            }
            xml_output = "";
            while (rs.next()) {
                xml_output = rs.getString(1);
            }
            stmt.close();
            rs.close();
        }catch (SQLException e){
            datacurenta = REPORT_UTILS.formatdata();
            pwLog.write(line+"Error: Getting File_Path " + datacurenta + newLine);
            pwLog.write(REPORT_UTILS.getCustomStackTrace(e));
            pwLog.flush();
            pwLog.close();
            REPORT_UTILS.cleanup(conn, stmt, rs, opstmt);
            return;
        }

        datacurenta = REPORT_UTILS.formatdata();
        //pwLog.write("Info: File_Path: " + xml_output + " " + datacurenta + newLine);
        //pwLog.flush();
        line=line+"Info: File_Path: " + xml_output + " " + datacurenta + newLine;


        ///creez aici folderele pentru batch si adhoc

        if(run_type.equals("adhoc")){//daca nu exista calea din xml_output atunci incerc sa creez folderele
            datacurenta= REPORT_UTILS.formatdata();
            line=line+"Info: "+"Creating "+xml_output+"  folder started. "+datacurenta+newLine;
            //pwLog.write(line);
            //pwLog.flush();

            if (( new File(xml_output)).exists()) { //+"/CASA"
                datacurenta= REPORT_UTILS.formatdata();
                line=line+"Info: "+xml_output+" folder exist. "+datacurenta+newLine;
                //pwLog.write(line);
               //pwLog.flush();
            }
            else {
                (new File(xml_output)).mkdirs(); //+"/CASA"
                datacurenta= REPORT_UTILS.formatdata();
                line=line+"Info: "+"Creating "+xml_output+" folder finished. "+datacurenta+newLine;
                //pwLog.write(line);
                //pwLog.flush();
            }

            //xml_output=xml_output+"/CASA";

            if(!( new File(xml_output)).exists()){
                //eroare, nu a putut sa creeze
                datacurenta = REPORT_UTILS.formatdata();
                pwLog.write(line+"Error: Couldn't create "+xml_output+" folder! " + datacurenta + newLine);
                pwLog.flush();
                pwLog.close();
                return;
            }
        }

        //todo select schema de folosit
        datacurenta= REPORT_UTILS.formatdata();
        line=line+"Info: Reading schema name started  "+datacurenta+newLine;
        //pwLog.write(line);
        //pwLog.flush();

        try{
            schemaName=REPORT_UTILS.getSchemaName(conn);
        }
        catch(Exception e)
        {
            datacurenta = REPORT_UTILS.formatdata();
            line=line+"SQL Error In table bv_system_parameters: Failed to get SCHEMA_NAME "+datacurenta+newLine;
            pwLog.write(line);
            pwLog.write(REPORT_UTILS.getCustomStackTrace(e));
            pwLog.flush();
            pwLog.close();
            return;
        }

        //todo APELARE PACHET PT ADHOC SAU BATCH (PT FIECARE CONT APELEAZA PACHET)
        if(run_type.equals("adhoc")){//ruleaza pt toate conturile din adhoc multe procese, multe statements

            boolean avem_conturi=false;
            try{
                String sqlConturiAdhoc="select a.branch_code "+//todo #### CAM INCET LA ADHOC
                        " , t.cust_ac_no "+
                        " , t.seq_no "+
                        " , case when reason='C' then 'Customer' when reason='I' then 'Internal Purpose' end as reason "+
                        " from "+schemaName+".STTM_CUST_STMT_CUSTOM t "+
                        " inner join "+schemaName+".sttm_cust_account a on t.cust_ac_no=a.cust_ac_no "+
                        " where t.status = 'U' AND t.auth_stat ='A' and t.record_stat = 'O' and t.print_mode='I'";
                stmt=conn.createStatement();
                rs=stmt.executeQuery(sqlConturiAdhoc);
                String query="begin ? :=statementgen_adhoc.accounts_set(?,?,?,?,?); end;";
                opstmt=(OracleCallableStatement)conn.prepareCall(query);
                if(rs.next()){ //while -- modificat 06.08.2020 pentru CPRD-2170

                    if(!avem_conturi){ //verific daca s-a facut is_eod doar la prima bucla
                        //verific daca s-a rulat is_eod pentru data bancara (prev_ank_date din fcbov) ---> adaugat pe 30.10.2019
                        String sql_eod_done=" select case when count(*)>0 then 'true' else 'false' end as ready from ("+
                                " select * from bv_run_log "+
                                " where lg_bank_date =(select prev_working_day from "+schemaName+".sttm_dates "+ //iau prev_bank_date pentru sucursala din bovsecurity (head office branch code)
                                " where branch_code =301) "+ // nvl((select ho_branch_code from bovsecurity.bv_system_parameters where type='FCUBE'),301) "+ //
                                " and lg_desc='End' "+
                                " and lg_program='is_eod')";

                        Statement stmt_eod=null;
                        ResultSet rs_eod=null;
                        String ready = "";
                        try{
                            stmt_eod = conn.createStatement();
                            rs_eod = stmt_eod.executeQuery(sql_eod_done);
                            while(rs_eod.next()){
                                ready=rs_eod.getString(1);
                            }
                            stmt_eod.close();
                            rs_eod.close();

                            if (ready.equals("false")){
                                //nu s-a rulat is_eod pt data bancara curenta (din baza de raportare) ---> ar trebui sa dau eroare.
                                datacurenta = REPORT_UTILS.formatdata();
                                pwLog.write(line+"Error: is_eod not run for current bank date! "+datacurenta+newLine);
                                pwLog.flush();
                                pwLog.close();
                                return;
                            }
                        }catch (Exception e){
                            datacurenta = REPORT_UTILS.formatdata();
                            pwLog.write(line+"Error: Couldn't determin is_eod is done "+datacurenta+newLine);
                            pwLog.flush();
                            pwLog.close();
                            return;
                        }
                    }

                    //todo cate un proces
                    avem_conturi=true;
                    datacurenta= REPORT_UTILS.formatdata();
                    line=line+"Info: statementgen_adhoc.accounts_set run for adhoc "+datacurenta+newLine; //--nu mai rulam pt fiecare cont-- account number "+rs.getString("cust_ac_no")+"  branch "+rs.getString("branch_code")+" "+datacurenta+newLine;
                    //pwLog.write(line);
                    //pwLog.flush();
                    //todo apeleaza pachet
                    opstmt.registerOutParameter(1, OracleTypes.VARCHAR);
                    opstmt.setNull(2,OracleTypes.NUMBER);
                    opstmt.registerOutParameter(2, OracleTypes.NUMBER);
                    opstmt.setNull(3,OracleTypes.DATE);
                    opstmt.registerOutParameter(3, OracleTypes.DATE);
                    opstmt.setString(4,"admin");
                    opstmt.setString(5,null);//(enviroment.equals("TEST")? null : rs.getString("branch_code"))); //GSIT
                    opstmt.setString(6,run_type);
                    //opstmt.setString(7,null); // rs.getString("cust_ac_no")); --> pcont nu se mai foloseste, si nu am mai dat nimic
                    //opstmt.setString(8,null); //rs.getString("reason")); //"test"); //motivul --> nu se mai foloseste nici pmotiv, i-am dat null
                    opstmt.execute();

                    String peroare=opstmt.getString(1);
					id_proces_adhoc=opstmt.getLong(2);
					line=line+"Info: ADHOC Process Id: "+id_proces_adhoc+newLine;
                    if(peroare!=null&&peroare.compareTo("OK")!=0){//todo ruleaza pachet pt fiecare cont adhoc in parte
                        conn.rollback();
                        datacurenta = REPORT_UTILS.formatdata();
                        line=line+"Error: In STATEMENTGEN_ADHOC.ACCOUNT_SET:" + peroare + " " + datacurenta + newLine;

                        //update with status E
                        stmt1=conn.createStatement();//prepared statement
                        stmt1.executeUpdate("update "+schemaName+".STTM_CUST_STMT_CUSTOM t set stmt_status='E', status='P' where t.status = 'U' AND t.auth_stat ='A' and t.record_stat = 'O' and t.print_mode='I' "+
                                " and exists(select 1 from stg_conturi_adhoc c where c.cont_adhoc=t.cust_ac_no and c.seq_no=t.seq_no and c.status='U')");
                        conn.commit();
                        stmt1.close();
                        pwLog.write(line);
                        pwLog.flush();
                        pwLog.close();
                        REPORT_UTILS.cleanup(conn,stmt,rs,opstmt);
                        return;
                    }
                    else{//update processing
                        stmt1=conn.createStatement();//prepared statement
                        stmt1.executeUpdate("update "+schemaName+".STTM_CUST_STMT_CUSTOM t set status='W' where t.status = 'U' AND t.auth_stat ='A' and t.record_stat = 'O' and t.print_mode='I' "+
                                " and exists(select 1 from stg_conturi_adhoc c where c.cont_adhoc=t.cust_ac_no and c.seq_no=t.seq_no and c.status='P')"); //cust_ac_no="+rs.getString("cust_ac_no")+" and seq_no="+rs.getInt("seq_no"));
                        conn.commit(); //am facut W dupa ce s-a rulat pachetul
                        stmt1.close();
                        datacurenta = REPORT_UTILS.formatdata();
                        //pwLog.write("Info: Executed STATEMENTGEN_ADHOC.ACCOUNT_SET" + " " + datacurenta + newLine);
                        //pwLog.flush();
                        line=line+"Info: Executed STATEMENTGEN_ADHOC.ACCOUNT_SET" + " " + datacurenta + newLine;
						REPORT_UTILS.updateProcessStatus(id_proces_adhoc,4,0,null,conn);//CLASA IN PROCESARE
                    }
                }
                rs.close();
                stmt.close();
                opstmt.close();
                if(avem_conturi==false){
                    File file=new File(pnumelog);
					pwLog.close(); //inchid log-ul
					if (file.length()==0) {file.delete();} //daca e gol atunci il sterg
                    REPORT_UTILS.cleanup(conn,stmt,rs,opstmt);
                    return; //dau return, nu mai scriu in log, se face un log pe zi
                }
            }
            catch (Exception e) {
                datacurenta = REPORT_UTILS.formatdata();
                pwLog.write(line+"SQL Error In table STTM_CUST_STMT_CUSTOM "+datacurenta+newLine);
                pwLog.write(REPORT_UTILS.getCustomStackTrace(e));
                pwLog.flush();
                pwLog.close();
                REPORT_UTILS.cleanup(conn,stmt,rs,opstmt);
                return;
            }

        }
        //daca am ajuns aici, atunci scriu in log:
        pwLog.write(line);
        pwLog.flush();
        //todo DE LUAT ID PROCES RULAT
        //todo pt runtype batch
        if(run_type.equals("batch")){


            //todo POATE RULA UN SINGUR PROCES LA UN MOMENT DATA, PACHETUL NU MAI RULEAZA PANA CAND NU TERMINA CLASA
            try {
                p=REPORT_UTILS.getProcessToRun(conn,pr_type,processId);//todo processID e -1 sau dat, daca e -1, ia ultimul proces cu status 3, else ia fix procesu ala
                if (p == null) {//procese cu status 2
                    throw new Exception("There are no processes to run right now");
                }
                //sau din interfata
            } catch (Exception e) {
                datacurenta = REPORT_UTILS.formatdata();
                pwLog.write("Error: "+datacurenta+newLine);
                pwLog.write(REPORT_UTILS.getCustomStackTrace(e));
                pwLog.flush();
                pwLog.close();
                REPORT_UTILS.cleanup(conn,stmt,rs,opstmt);
                return;
            }
            REPORT_UTILS.updateProcessStatus(p.getId(),4,0,null,conn);//CLASA IN PROCESARE

            DateFormat dfAnLunaZi = new SimpleDateFormat("yyyyMMdd");
            String datacurentaAnLunaZi = dfAnLunaZi.format( new java.util.Date());

            //todo creare folder parinte (@@@@@@@@@@@@@@@@@@@@@ VERIFICARE DACA EXISTA DEJA ?)
            xml_output=xml_output+datacurentaAnLunaZi+"_"+((p.getBranch()==null||p.getBranch().isEmpty())?"":p.getBranch()+"_")+p.getBankDate();


            if(!new File(xml_output).exists())
            {
                new File(xml_output).mkdir();
            }
            //todo crearea folderelor child in care se pun xlm-urile
            datacurenta= REPORT_UTILS.formatdata();
            line="Info: "+"Creating group_by_ACCOUNT folder started. "+datacurenta+newLine;
            pwLog.write(line);
            pwLog.flush();

            if (( new File(xml_output+"/group_by_ACCOUNT")).exists()) {
                System.out.println("group_by_ACCOUNT folder exist. ");
                datacurenta= REPORT_UTILS.formatdata();
                line="Info: "+"group_by_ACCOUNT folder exist. "+datacurenta+newLine;
                pwLog.write(line);
                pwLog.flush();
            }
            else {
                (new File(xml_output+"/group_by_ACCOUNT")).mkdir();
                System.out.println("Creating group_by_ACCOUNT folder finished.");
                datacurenta= REPORT_UTILS.formatdata();
                line="Info: "+"Creating group_by_ACCOUNT folder finished. "+datacurenta+newLine;
                pwLog.write(line);
                pwLog.flush();
            }

            datacurenta= REPORT_UTILS.formatdata();
            line="Info: "+"Creating group_by_BRANCH folder started. "+datacurenta+newLine;
            pwLog.write(line);
            pwLog.flush();

            if (( new File(xml_output+"/group_by_BRANCH")).exists()) {
                System.out.println("group_by_BRANCH folder exist.  ");
                datacurenta= REPORT_UTILS.formatdata();
                line="Info: "+"group_by_BRANCH folder exist. "+datacurenta+newLine;
                pwLog.write(line);
                pwLog.flush();
            }
            else {
                (new File(xml_output+"/group_by_BRANCH")).mkdir();
                System.out.println("Creating group_by_BRANCH folder finished.");
                datacurenta= REPORT_UTILS.formatdata();
                line="Info: "+"Creating group_by_BRANCH folder finished. "+datacurenta+newLine;
                pwLog.write(line);
                pwLog.flush();
            }

            datacurenta= REPORT_UTILS.formatdata();
            line="Info: "+"Creating group_by_ADDRESS folder started. "+datacurenta+newLine;
            pwLog.write(line);
            pwLog.flush();

            if (( new File(xml_output+"/group_by_ADDRESS")).exists()) {
                System.out.println("group_by_ADDRESS folder exist. ");
                datacurenta= REPORT_UTILS.formatdata();
                line="Info: "+"group_by_ADDRESS folder exist. "+datacurenta+newLine;
                pwLog.write(line);
                pwLog.flush();
            }
            else {
                (new File(xml_output+"/group_by_ADDRESS")).mkdir();
                System.out.println("Creating group_by_ADDRESS folder finished.");
                datacurenta= REPORT_UTILS.formatdata();
                line="Info: "+"Creating group_by_ADDRESS folder finished. "+datacurenta+newLine;
                pwLog.write(line);
                pwLog.flush();
            }

            //todo folder care contine toate XML-urile
            datacurenta= REPORT_UTILS.formatdata();
            line="Info: "+"Creating XML folder started. "+datacurenta+newLine;
            pwLog.write(line);
            pwLog.flush();

            if (( new File(xml_output+"/XML")).exists()) {
                System.out.println("XML folder exist. ");
                datacurenta= REPORT_UTILS.formatdata();
                line="Info: "+"XML folder exist. "+datacurenta+newLine;
                pwLog.write(line);
                pwLog.flush();
            }
            else {
                (new File(xml_output+"/XML")).mkdir();
                System.out.println("Creating XML folder finished.");
                datacurenta= REPORT_UTILS.formatdata();
                line="Info: "+"Creating XML folder finished. "+datacurenta+newLine;
                pwLog.write(line);
                pwLog.flush();
            }
			
			//todo folder Large_Xml_Statements 05.05.2021 - mail Busuttil: BOVAsig Pending CR & DEV Refresh
            datacurenta= REPORT_UTILS.formatdata();
            line="Info: "+"Creating Large_Xml_Statements folder started. "+datacurenta+newLine;
            pwLog.write(line);
            pwLog.flush();

            if (( new File(xml_output+"/Large_Xml_Statements")).exists()) {
                System.out.println("Large_Xml_Statements folder exist. ");
                datacurenta= REPORT_UTILS.formatdata();
                line="Info: "+"Large_Xml_Statements folder exist. "+datacurenta+newLine;
                pwLog.write(line);
                pwLog.flush();
            }
            else {
                (new File(xml_output+"/Large_Xml_Statements")).mkdir();
                System.out.println("Creating Large_Xml_Statements folder finished.");
                datacurenta= REPORT_UTILS.formatdata();
                line="Info: "+"Creating Large_Xml_Statements folder finished. "+datacurenta+newLine;
                pwLog.write(line);
                pwLog.flush();
            }	
        }
        //todo citeste alti parametrii
        try{
            stmt=conn.createStatement();
            rs=stmt.executeQuery("select pr_valoare1_EN, pr_valoare2_EN from bv_parametrii where pr_nume='DIRECT_MARKETING' ");

            while(rs.next()) {
                xmlDirectMarketing2=rs.getString("pr_valoare2_EN");
                xmlDirectMarketing1=rs.getString("pr_valoare1_EN");
                if (xmlDirectMarketing1==null) xmlDirectMarketing1="";
                if (xmlDirectMarketing2==null) xmlDirectMarketing2="";
            }
            rs.close();
            stmt.close();

            stmt=conn.createStatement();
            rs=stmt.executeQuery("select pr_valoare1_EN, pr_valoare2_EN from bv_parametrii where pr_nume='DEPOSIT_COMPENSATION' ");
            while(rs.next()) {
                xmlDepCompensationSch2=rs.getString("pr_valoare2_EN");
                xmlDepCompensationSch1=rs.getString("pr_valoare1_EN");
                if (xmlDepCompensationSch1==null) xmlDepCompensationSch1="";
                if (xmlDepCompensationSch2==null) xmlDepCompensationSch2="";
            }
            rs.close();
            stmt.close();

            stmt=conn.createStatement();
            rs=stmt.executeQuery("select pr_valoare1_EN, pr_valoare2_EN from bv_parametrii where pr_nume='DEDUCT_FINAL_WITHOLDING_TAX' ");
            while(rs.next()) {
                xmlWitholding_Tax2=rs.getString("pr_valoare2_EN");
                xmlWitholding_Tax1=rs.getString("pr_valoare1_EN");
                if (xmlWitholding_Tax1==null) xmlWitholding_Tax1="";
                if (xmlWitholding_Tax2==null) xmlWitholding_Tax2="";
            }
            rs.close();
            stmt.close();

            stmt=conn.createStatement();
            rs=stmt.executeQuery("select pr_valoare1_ro from bv_parametrii t where pr_nume='BANK_BIC' and pr_id=1");//SELECT clearing_bank_code FROM "+schemaName+".STTM_BRANCH WHERE BRANCH_CODE='300'");

            while (rs.next()) {
                xmlBankBIC=rs.getString("pr_valoare1_ro"); //clearing_bank_code");
                if (xmlBankBIC==null) xmlBankBIC="";
            }
            rs.close();
            stmt.close();

            //todo adresa banca o ia odata la inceput
            adresa=REPORT_UTILS.getAdresaBanca(conn);
        }
        catch(Exception e)
        {
            datacurenta= REPORT_UTILS.formatdata();
            line="Error: "+datacurenta+newLine;
            pwLog.write(line);
            pwLog.write(REPORT_UTILS.getCustomStackTrace(e));
            pwLog.flush();
            pwLog.close();
            REPORT_UTILS.cleanup(conn,stmt,rs,opstmt);
            return;
        }
        //long idProcessAdhoc=-1;//pt update id process adhoc (cand da crash)
        try{
            int totalStatements = -1;
            try (Statement countStmt = conn.createStatement();
                 ResultSet countRs = countStmt.executeQuery(
                         "select count(distinct s.bv_account_number) from bv_statements s where s.bv_status=1"
                                 + (run_type.equals("adhoc") ? " and nvl(s.adhoc_flag,'N')='Y'" : " and nvl(s.adhoc_flag,'N')<>'Y'"))) {
                if (countRs.next()) {
                    totalStatements = countRs.getInt(1);
                }
            } catch (SQLException ignored) {
                totalStatements = -1;
            }
            ProgressReporter.generationPhaseStart(totalStatements, xml_output);

            stmt=conn.createStatement();
            stmt.setFetchSize(1000);
            rs=stmt.executeQuery(sql+(run_type.equals("adhoc") ? " and nvl(s.adhoc_flag,'N')='Y'" : " and nvl(s.adhoc_flag,'N')<>'Y'  ")
                    +" order by s.bv_branch, s.bv_account_number, t.ac_entry_sr_no");
            pstmt=conn.prepareStatement("update bv_statements set bv_status=? where bv_id=?");
            if(run_type.equals("adhoc")){
                pstmtUpdateAdhoc1=conn.prepareStatement("update " + schemaName + ".STTM_CUST_STMT_CUSTOM t set stmt_status='D',status='P' where t.status = 'W' AND t.auth_stat ='A' and t.record_stat = 'O' and t.print_mode='I'" +
                        " and cust_ac_no=?");
            }
            long stmt_id=0;
            String ACCOUNT_NUMBER = "";
            String OUTPUTFILE = "";
            String START_DATE="";
            String END_DATE="";
            String STMT_NUMBER="";
            String xmlCustomerBRANCH_CODE = "";
            String INITIAL_BALANCE="";
            String FINAL_BALANCE="";
            String StatementType="";
            String xmlProductName = "";
            String xmlCustomer_Desc = "";
            String direct_marketing = "";
            String dep_sch_non_eligible ="";
            String DEDUCT_FINAL_WITHOLDING_TAX = "";
            String xmlDebitInterestRate ="";
            String xmlExcessInterest = "";
            String DR_INTRT_FLAG = "";
            String DR_INTRT_ADDXS_FLAG = "";
            String xmlStmt_del_method = "";
            String xmlChargesIncurred = "";
            String total_dr = "";
            String total_cr = "";
            String account_type = "";
            String stmt_of_fees_req ="";
            String xmlTdMaturity = "";
            String xmlTdTermPeriod = "";
            String xmlTdCrIntRate = "";
            String xmlTdCapitalDispInstr = "";
            String xmlTdIntDispInstr = "";
            String xmlCustomerIBAN="";
            String xmlCurrency="";
            String xmlCustomer_ADDRESS_LINE1="";
            String xmlCustomer_ADDRESS_LINE2="";
            String xmlCustomer_ADDRESS_LINE3="";
            String xmlCustomer_ADDRESS_LINE4="";
            String xmlPostal_Code="";
            String xmlCustomer_Country="";
            String xmlBankBranch="";
            String customer_type="";
            String xmlInterestEarned="";
            String xmlInterestIncurred="";
            String xmlTdStartDate="";

            //tranzactii
            String acvw_module = "";
            String xmlTRN_REF_NO = "";
            String xmlTRN_CODE = "";
            String xmlTRN_DT = "";
            String xmlFCY_AMOUNT = "";
            String auxDRCR_IND = "";
            String xmlTRN_Description = "";
            String xmlTXN_CCY = "";
            String xmlOFS_CCY = "";
            String xmlOFS_AMOUNT = "";
            String xmlEXCH_RATE = "";
            String xmlVALUE_DT = "";
            String xmlNARRATIVE = "";
            String xmlCHQ_NUMBER = "";
            String xmlaccount_designation = "";
            String xmlDETAILS1 = "";
            String xmlDETAILS2 = "";
            String xmlDETAILS3 = "";
            String xmlDETAILS4 = "";
            String xmlDETAILS5 = "";
            String xmlDETAILS6 = "";
            String xmlDETAILS7 = "";
            String xmlDETAILS8 = "";
            String ac_entry_sr_no = "";
            String xmlTRN_DescriptionMAX = "";
            String xmlProduct_code="";

            int exchange = 0;
            int NrTranzactii=0;
            int xmlIndentNumber=1;
            double sold=0;

            int j =0;
            //rs.setFetchSize(500);
            //using 250* RAM PER ROW at a given time, daca sunt 1000 de randuri face 4 drumuri la baza de date, stocheaza 250 in ram, in memorie
            //rows are fetched from local when .next()
            //fetch size e un hint
            //by default e 10
            String statement="";
            BufferedWriter fw=null;
            //System.out.println("sql="+sql);
            while(rs.next()){
                ACCOUNT_NUMBER = rs.getString("bv_account_number");

                //todo se schimba statement
                if (!statement.equals(ACCOUNT_NUMBER)){
                    //todo se inchide statement
                    if(!statement.equals("")){//daca s-a schimbat account_number
                        j++;
                        //partea de sfarsit a extrasului.
                        fw.write(String.format("\t\t\t<Transaction>\r\n"));
                        fw.write(String.format("\t\t\t\t<TransactionRefNo></TransactionRefNo>\r\n"));
                        fw.write(String.format("\t\t\t\t<TransactionDate>%s</TransactionDate>\r\n", END_DATE));
                        fw.write(String.format("\t\t\t\t<TransactionType></TransactionType>\r\n"));
                        fw.write(String.format("\t\t\t\t<TransactionDescription>Closing balance</TransactionDescription>\r\n"));
                        fw.write(String.format("\t\t\t\t<Withdrawals></Withdrawals>\r\n"));
                        fw.write(String.format("\t\t\t\t<Deposits></Deposits>\r\n"));
                        fw.write(String.format("\t\t\t\t<BalanceIn>%s</BalanceIn>\r\n", format_sold.format(sold).replaceAll("^-(?=0(\\.0*)?$)", "")));
                        fw.write(String.format("\t\t\t\t<IndentNumber>1</IndentNumber>\r\n"));
                        fw.write(String.format("\t\t\t</Transaction>\r\n"));
                        fw.write(String.format("\t\t</TransactionsList>\r\n"));

                        if (account_type.compareTo("TD") != 0) { //nu afisez pentru TD
                            fw.write(String.format("\t\t<TotalWithdrawals>%s</TotalWithdrawals>\r\n", total_dr));
                            fw.write(String.format("\t\t<TotalDeposits>%s</TotalDeposits>\r\n", total_cr));
                        }
                        fw.write(String.format("\t\t<ClosingBalance>%s</ClosingBalance>\r\n", FINAL_BALANCE));
                        fw.write(String.format("\t\t<TermsAndConditionsInMaltese>Terms and Conditions in Maltese.doc</TermsAndConditionsInMaltese>\r\n"));
                        fw.write(String.format("\t\t<TermsAndConditionsInEnglish>Terms and Conditions in English.doc</TermsAndConditionsInEnglish>\r\n"));
                        fw.write(String.format("\t\t<TotalTransactionNumber>%d</TotalTransactionNumber>\r\n", NrTranzactii));
                        fw.write(String.format("\t</Body>\r\n"));
                        fw.write(String.format("</Statement>\r\n"));
                        fw.write(String.format("</Statements>\r\n"));
                        fw.close();

                        //todo update cu statusul 3 pe statement
                        /*stmt1 = conn.createStatement();//file name unic gen
                        stmt1.executeUpdate("update bv_statements a set a.bv_status=3 where bv_account_number=" + ACCOUNT_NUMBER + " and bv_file_name='" + OUTPUTFILE + "'");
                        conn.commit();
                        stmt1.close();*/
                        if(stmt_id!=0) {//todo new ###
                            pstmt.setString(1, "3");
                            pstmt.setLong(2, stmt_id);
                            pstmt.executeUpdate();
                        }
                        if (j % 1000 == 0) {
                            conn.commit();
                        }

                        if (run_type.equals("adhoc")) {//todo UPDATE PROCESS ADHOC
                            //todo update proces finalizat
                            //todo pentru Adhoc fa update pe procese ca finalizat UPDATE PE PROCESU ALA
                            //todo update status proces pidProcess
                            pstmtUpdateAdhoc1.setString(1,statement);//face status p
                            pstmtUpdateAdhoc1.executeUpdate();
                            //REPORT_UTILS.updateProcessStatus(idProcessAdhoc, 10, 0,null, conn);//todo update process status, fara eroare
                        }
                        datacurenta = REPORT_UTILS.formatdata();
                        line = "Info: XML file generation finished: " + OUTPUTFILE + " Transactions:" + NrTranzactii + " " + datacurenta + newLine;
                        pwLog.write(line);
                        pwLog.flush();
                        File finishedFile = new File(xml_output + "/" + OUTPUTFILE);
                        ProgressReporter.generationFileDone(OUTPUTFILE, xml_output, statement, NrTranzactii,
                                finishedFile.exists() ? finishedFile.length() : -1L, j, totalStatements);

                        //idProcessAdhoc=-1;

                    }
                    //todo se iau date statement
                    statement=ACCOUNT_NUMBER;
                    stmt_id=rs.getLong("bv_id");
                    OUTPUTFILE = rs.getString("bv_file_name");
                    START_DATE = rs.getString("date_from");
                    END_DATE = rs.getString("date_to");
                    STMT_NUMBER = rs.getString("bv_stmt_number");
                    xmlCustomerBRANCH_CODE = rs.getString("bv_branch"); //xmlBankBranch
                    INITIAL_BALANCE = rs.getString("BV_INITIAL_BALANCE");
                    FINAL_BALANCE = rs.getString("BV_FINAL_BALANCE");
                    StatementType = rs.getString("bv_stmt_reason");
                    xmlProductName = rs.getString("bv_account_class");
                    xmlProductName=REPORT_UTILS.replaceCharacter(xmlProductName); //inlocuiesc caractere speciale
                    xmlCustomer_Desc = rs.getString("bv_ac_desc");
                    xmlCustomer_Desc=REPORT_UTILS.replaceCharacter(xmlCustomer_Desc); //inlocuiesc caractere speciale
                    direct_marketing = rs.getString("direct_marketing_opt_out");
                    dep_sch_non_eligible = rs.getString("dep_sch_non_eligible");
                    DEDUCT_FINAL_WITHOLDING_TAX = rs.getString("DEDUCT_FINAL_WITHOLDING_TAX");
                    xmlDebitInterestRate = rs.getString("DR_INTRT_FINAL");
                    xmlExcessInterest = rs.getString("DR_INTRT_ADDXS_FINAL");
                    DR_INTRT_FLAG = rs.getString("DR_INTRT_FLAG");
                    DR_INTRT_ADDXS_FLAG = rs.getString("DR_INTRT_ADDXS_FLAG");
                    xmlStmt_del_method = rs.getString("STMT_DEL_METHOD");
                    xmlChargesIncurred = rs.getString("CHARGES_INCURRED");
                    total_dr = rs.getString("total_dr");
                    total_cr = rs.getString("total_cr");
                    account_type = rs.getString("bv_account_type");
                    stmt_of_fees_req = rs.getString("stmt_of_fees_req");
                    xmlTdStartDate = rs.getString("TD_START_DATE");//adaugat pe 20.09.2019
                    xmlTdMaturity = rs.getString("td_maturity");
                    xmlTdTermPeriod = rs.getString("TD_TERM_PERIOD");
                    xmlTdCrIntRate = rs.getString("td_cr_int_rate");
                    xmlTdCapitalDispInstr = rs.getString("TD_CAPITAL_DISP_INSTR");
                    xmlTdIntDispInstr = rs.getString("TD_INTEREST_DISP_INSTR");
                    xmlCustomerIBAN = rs.getString("iban_ac_no");
                    xmlCurrency = rs.getString("ccy");

                    customer_type=rs.getString("customer_type");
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
                    xmlPostal_Code=REPORT_UTILS.replaceCharacter(xmlPostal_Code); //inlocuiesc caractere speciale
                    xmlBankBranch=rs.getString("branch_name");
                    xmlBankBranch=REPORT_UTILS.replaceCharacter(xmlBankBranch); //inlocuiesc caractere speciale
                    xmlInterestEarned=rs.getString("interest_earned");
                    xmlInterestIncurred=rs.getString("interest_incurred");
                    //idProcessAdhoc=rs.getLong("bv_process");//id process adhoc

                    if (xmlCustomerIBAN == null) xmlCustomerIBAN = "";
                    if (xmlCurrency == null) xmlCurrency = "";
                    if (OUTPUTFILE == null) OUTPUTFILE = "";
                    if (START_DATE == null) START_DATE = "";
                    if (END_DATE == null) END_DATE = "";
                    if (STMT_NUMBER == null) STMT_NUMBER = "";
                    if (INITIAL_BALANCE == null) INITIAL_BALANCE = "0.00";
                    if (FINAL_BALANCE == null) FINAL_BALANCE = "0.00";
                    if (StatementType == null) StatementType = "";
                    if (xmlProductName == null) xmlProductName = "";
                    if (xmlCustomer_Desc == null) xmlCustomer_Desc = "";
                    if (xmlCustomerBRANCH_CODE == null) xmlCustomerBRANCH_CODE = "";
                    if (direct_marketing == null) direct_marketing = "";
                    if (dep_sch_non_eligible == null) dep_sch_non_eligible = "";
                    if (DEDUCT_FINAL_WITHOLDING_TAX == null) DEDUCT_FINAL_WITHOLDING_TAX = "";
                    if (xmlDebitInterestRate == null) xmlDebitInterestRate = "0.00";
                    if (xmlExcessInterest == null) xmlExcessInterest = "0.00";
                    if (DR_INTRT_FLAG == null) DR_INTRT_FLAG = "";
                    if (DR_INTRT_ADDXS_FLAG == null) DR_INTRT_ADDXS_FLAG = "";
                    if (xmlStmt_del_method == null) xmlStmt_del_method = "";
                    if (xmlChargesIncurred == null) xmlChargesIncurred = "0.00";
                    if (total_cr == null) total_cr = "0.00";
                    if (total_dr == null) total_dr = "0.00";
                    if (account_type == null) account_type = "";
                    if (xmlTdMaturity == null) xmlTdMaturity = "";
                    if (xmlTdTermPeriod == null) xmlTdTermPeriod = "";
                    if (xmlTdCrIntRate == null) xmlTdCrIntRate = "0.00";
                    if (xmlTdCapitalDispInstr == null) xmlTdCapitalDispInstr = "";
                    if (xmlTdIntDispInstr == null) xmlTdIntDispInstr = "";
                    if (stmt_of_fees_req == null) stmt_of_fees_req = "";

                    if (xmlInterestEarned == null) xmlInterestEarned = "0.00";
                    if (xmlInterestIncurred == null) xmlInterestIncurred = "0.00";
                    if(customer_type==null)customer_type="";
                    if(xmlBankBranch==null)xmlBankBranch="";
                    if(xmlCustomer_Country==null)xmlCustomer_Country="";
                    if(xmlPostal_Code==null)xmlPostal_Code="";
                    if(xmlCustomer_ADDRESS_LINE1==null)xmlCustomer_ADDRESS_LINE1="";
                    if(xmlCustomer_ADDRESS_LINE2==null)xmlCustomer_ADDRESS_LINE2="";
                    if(xmlCustomer_ADDRESS_LINE3==null)xmlCustomer_ADDRESS_LINE3="";
                    if(xmlCustomer_ADDRESS_LINE4==null)xmlCustomer_ADDRESS_LINE4="";

                    //todo update status 2 statement
                    /*stmt1 = conn.createStatement();//todo prepared statement outside the loop would be better
                    stmt1.executeUpdate("update bv_statements a set a.bv_status=2 where bv_account_number=" + ACCOUNT_NUMBER + " and bv_file_name='" + OUTPUTFILE + "'");
                    conn.commit();
                    stmt1.close();*/
                    if(stmt_id!=0) {//todo new ###
                        pstmt.setString(1, "2");
                        pstmt.setLong(2, stmt_id);
                        pstmt.executeUpdate();
                    }

                    //todo CREARE EXTRAS XML '/groupby_adress/nume' etc sau doar nume la adhoc
                    File outputFile = new File(xml_output +"/"+ OUTPUTFILE);//todo creaza new file (un fisier per cont)
                    ProgressReporter.generationFileStart(OUTPUTFILE, xml_output, ACCOUNT_NUMBER, j, totalStatements);
                    fw = new BufferedWriter(new FileWriter(outputFile), 65536);

                    //todo @@@@@@@@@@@@@@@@@@ Scriere in xml
                    datacurenta = REPORT_UTILS.formatdata();
                    line = "Info: Statement for  " + ACCOUNT_NUMBER + " from " + START_DATE + " to " + END_DATE + " STMT_NUMBER " + STMT_NUMBER + " Initial balance  " + INITIAL_BALANCE + " Final balance " + FINAL_BALANCE + " Total debit " + total_dr + " Total Credit " + total_cr + " " + datacurenta + newLine;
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
                    //todo adresa banca
                    Set<String> chei = adresa.keySet();
                    for (String i : chei) {
                        fw.write(String.format("\t\t\t<%s>%s</%s>\r\n", i, REPORT_UTILS.replaceCharacter(adresa.get(i)), i)); //Bank Address
                    }
                    fw.write(String.format("\t\t</BankAddress>\r\n"));
                    fw.write(String.format("\t\t<BankRegNo>C 2833</BankRegNo>\r\n"));
                    if (account_type.compareTo("TD") == 0) {
                        fw.write(String.format("\t\t<BankBIC>VALLMTMT</BankBIC>\r\n"));
                    } else {
                        fw.write(String.format("\t\t<BankBIC>%s</BankBIC>\r\n", xmlBankBIC));
                    }
                    if (account_type.compareTo("TD") == 0) { //nu afisez tag-ul pentru TD
                        fw.write(String.format("\t\t<StatementTitle>CERTIFICATE OF FIXED DEPOSIT</StatementTitle>\r\n")); //CERTIFICATE OF FIXED DEPOSIT
                    } else {
                        fw.write(String.format("\t\t<StatementTitle>STATEMENT OF ACCOUNT</StatementTitle>\r\n"));   // TITLU // BOV CASA/OD Account
                    }
                    //if (account_type.compareTo("TD") != 0) { //nu afisez tag-ul pentru TD
                    //il afisez si pentru TD --- CUAT-608
                    fw.write(String.format("\t\t<ProductName>%s</ProductName>\r\n", xmlProductName));
                    //}
                    fw.write(String.format("\t\t<StatementPeriod>FROM %s TO %s</StatementPeriod>\r\n", START_DATE, END_DATE));    //PERIOADA   START_DATE, END_DATE
                    fw.write(String.format("\t\t<StatementRef>%s</StatementRef>\r\n", STMT_NUMBER));
                    fw.write(String.format("\t\t<StatementGenerationReason>%s</StatementGenerationReason>\r\n", StatementType));

                    fw.write(String.format("\t\t<CustomerName>%s</CustomerName>\r\n", xmlCustomer_Desc));
                    fw.write(String.format("\t\t<CustomerAddress>\r\n"));
                    fw.write(String.format("\t\t\t<ADDRESS_LINE1>%s</ADDRESS_LINE1>\r\n", xmlCustomer_ADDRESS_LINE1));
                    fw.write(String.format("\t\t\t<ADDRESS_LINE2>%s</ADDRESS_LINE2>\r\n", xmlCustomer_ADDRESS_LINE2));
                    fw.write(String.format("\t\t\t<ADDRESS_LINE3>%s</ADDRESS_LINE3>\r\n", xmlCustomer_ADDRESS_LINE3));
                    fw.write(String.format("\t\t\t<ADDRESS_LINE4>%s</ADDRESS_LINE4>\r\n", xmlCustomer_ADDRESS_LINE4));
                    fw.write(String.format("\t\t\t<POST_CODE>%s</POST_CODE>\r\n", xmlPostal_Code));
                    fw.write(String.format("\t\t\t<Country>%s</Country>\r\n", xmlCustomer_Country));
                    fw.write(String.format("\t\t</CustomerAddress>\r\n"));
                    fw.write(String.format("\t\t<BranchReturnCode>RTN %s</BranchReturnCode>\r\n", xmlCustomerBRANCH_CODE));
                    fw.write(String.format("\t\t<CustomerAccountNumber>%s</CustomerAccountNumber>\r\n", ACCOUNT_NUMBER));
                    if (account_type.compareTo("TD") != 0) { //nu afisez tag-ul pentru TD
                        fw.write(String.format("\t\t<CustomerIBAN>%s</CustomerIBAN>\r\n", xmlCustomerIBAN));
                    }
                    if (DEDUCT_FINAL_WITHOLDING_TAX.compareTo("Y") == 0) {
                        fw.write(String.format("\t\t<TaxDeclaration>%s</TaxDeclaration>\r\n", xmlWitholding_Tax2));
                    } else {
                        fw.write(String.format("\t\t<TaxDeclaration>%s</TaxDeclaration>\r\n", xmlWitholding_Tax1));
                    }

                    fw.write(String.format("\t\t<BankBranch>%s</BankBranch>\r\n", xmlBankBranch));
                    fw.write(String.format("\t\t<Currency>%s</Currency>\r\n", xmlCurrency));
                    sold = Double.valueOf(INITIAL_BALANCE);
                    fw.write(String.format("\t\t<PreviousBalance>%s</PreviousBalance>\r\n", format_sold.format(sold).replaceAll("^-(?=0(\\.0*)?$)", "")));

                    if (DR_INTRT_FLAG.compareTo("Y") == 0) {
                        fw.write(String.format("\t\t<DebitInterestRate>\r\n"));
                        xmlDebitInterestRate = xmlDebitInterestRate + "%";
                        fw.write(String.format("\t\t\t<DebitInterestVal>%s</DebitInterestVal>\r\n", xmlDebitInterestRate));
                        if (Double.valueOf(xmlExcessInterest) != 0) {
                            xmlExcessInterest = "+" + xmlExcessInterest + "%";
                            fw.write(String.format("\t\t\t<DebitIntExVal>(%s EXCESS INTEREST)</DebitIntExVal>\r\n", xmlExcessInterest));
                        }
                        fw.write(String.format("\t\t</DebitInterestRate>\r\n"));
                    } else if (DR_INTRT_ADDXS_FLAG.compareTo("Y") == 0) {
                        fw.write(String.format("\t\t<DebitInterestRate>\r\n"));
                        xmlDebitInterestRate = xmlDebitInterestRate + "%";
                        fw.write(String.format("\t\t\t<DebitInterestVal>%s</DebitInterestVal>\r\n", xmlDebitInterestRate));
                        if (Double.valueOf(xmlExcessInterest) != 0) {
                            xmlExcessInterest = "+" + xmlExcessInterest + "%";
                            fw.write(String.format("\t\t\t<DebitIntExVal>(%s EXCESS INTEREST)</DebitIntExVal>\r\n", xmlExcessInterest));
                        }
                        fw.write(String.format("\t\t</DebitInterestRate>\r\n"));
                    }

                    if (account_type.compareTo("TD") != 0) {
                        fw.write(String.format("\t\t<InterestEarned>%s</InterestEarned>\r\n", xmlInterestEarned));
                        fw.write(String.format("\t\t<InterestIncurred>%s</InterestIncurred>\r\n", xmlInterestIncurred));
                        if (stmt_of_fees_req.compareTo("N") == 0) {
                            fw.write(String.format("\t\t<ChargesIncurred>%s</ChargesIncurred>\r\n", xmlChargesIncurred));
                        } else
                        if (stmt_of_fees_req.compareTo("Y") == 0 && customer_type.compareTo("C") == 0) {
                            fw.write(String.format("\t\t<ChargesIncurred>%s</ChargesIncurred>\r\n", xmlChargesIncurred));
                        }
                        else {
                            fw.write(String.format("\t\t<ChargesIncurred></ChargesIncurred>\r\n")); //pentru CUAT-892 --modificat 03.09.2019
                        }
                    } // de la if (account_type.compareTo("TD")!=0)
                    fw.write(String.format("\t\t<ReminderInfo>ReminderInfo.doc</ReminderInfo>\r\n"));
                    if (direct_marketing.compareTo("Y") == 0) {//direct_marketing_opt_out=Y  se afiseaza valoareEN2
                        fw.write(String.format("\t\t<DirectMarketing>%s</DirectMarketing>\r\n", xmlDirectMarketing2));// //CSIT-2674
                    } else {
                        fw.write(String.format("\t\t<DirectMarketing>%s</DirectMarketing>\r\n", xmlDirectMarketing1));//
                    }
                    if (dep_sch_non_eligible.compareTo("Y") == 0) {
                        fw.write(String.format("\t\t<DepositCompensationScheme>%s</DepositCompensationScheme>\r\n", xmlDepCompensationSch2));//xmlDeposit_Compensation));
                    } else {
                        fw.write(String.format("\t\t<DepositCompensationScheme>%s</DepositCompensationScheme>\r\n", xmlDepCompensationSch1));
                    }
                    if (account_type.compareTo("TD") == 0) { //modificat 01.10.2019 --pentru CUAT-608
                        fw.write(String.format("\t\t<MaturityInstructions>Please be informed that you may communicate your maturity instructions at any point in time up to the maturity date.  The instructions (i.e withdrawal or deposit) will be effected on the maturity date of the Term Deposit.</MaturityInstructions>\r\n"));
                    }
                    fw.write(String.format("\t\t<StatementDeliveryMethod>%s</StatementDeliveryMethod>\r\n", xmlStmt_del_method));

                    if (account_type.compareTo("TD") == 0) {

                        fw.write(String.format("\t\t<Td_CapitalAmount>%s</Td_CapitalAmount>\r\n", FINAL_BALANCE));
                        fw.write(String.format("\t\t<Td_StartDate>%s</Td_StartDate>\r\n", xmlTdStartDate));// START_DATE)); modificat pe 20.09.2019 --pentru CUAT-608
                        fw.write(String.format("\t\t<Td_Maturity>%s</Td_Maturity>\r\n", xmlTdMaturity));
                        fw.write(String.format("\t\t<Td_TermPeriod>%s</Td_TermPeriod>\r\n", xmlTdTermPeriod));
                        fw.write(String.format("\t\t<Td_CreditInterestRate>%s</Td_CreditInterestRate>\r\n", xmlTdCrIntRate));
                        fw.write(String.format("\t\t<Td_CapitalDisposalInstruction>%s</Td_CapitalDisposalInstruction>\r\n", xmlTdCapitalDispInstr));
                        fw.write(String.format("\t\t<Td_InterestDisposalInstructions>%s</Td_InterestDisposalInstructions>\r\n", xmlTdIntDispInstr));

                    }
                    //TODO SCRIERE TRANZACTII
                    fw.write(String.format("\t\t<TransactionsList>\r\n"));
                    fw.write(String.format("\t\t\t<Transaction>\r\n"));
                    fw.write(String.format("\t\t\t\t<TransactionRefNo></TransactionRefNo>\r\n"));
                    fw.write(String.format("\t\t\t\t<TransactionDate>%s</TransactionDate>\r\n", START_DATE));
                    fw.write(String.format("\t\t\t\t<TransactionType></TransactionType>\r\n"));
                    fw.write(String.format("\t\t\t\t<TransactionDescription>Previous balance</TransactionDescription>\r\n"));
                    fw.write(String.format("\t\t\t\t<Withdrawals></Withdrawals>\r\n"));
                    fw.write(String.format("\t\t\t\t<Deposits></Deposits>\r\n"));
                    fw.write(String.format("\t\t\t\t<BalanceIn>%s</BalanceIn>\r\n", format_sold.format(sold).replaceAll("^-(?=0(\\.0*)?$)", "")));
                    fw.write(String.format("\t\t\t\t<IndentNumber>1</IndentNumber>\r\n"));
                    fw.write(String.format("\t\t\t</Transaction>\r\n"));

                    NrTranzactii = 0;
                    exchange = 0;
                }//end if(!statement.equal(.....

                acvw_module = rs.getString("module");
                xmlTRN_REF_NO = rs.getString("TRN_REF_NO");
                xmlTRN_CODE = rs.getString("TRN_CODE");
                xmlTRN_DT = rs.getString("TRN_DT");
                xmlFCY_AMOUNT = rs.getString("FCY_AMOUNT");
                auxDRCR_IND = rs.getString("DRCR_IND");
                xmlTRN_Description = rs.getString("TRN_DESC");
                xmlTRN_Description=REPORT_UTILS.replaceCharacter(xmlTRN_Description); //inlocuiesc caractere speciale
                xmlTXN_CCY = rs.getString("TXN_CCY");
                xmlOFS_CCY = rs.getString("OFS_CCY");
                xmlOFS_AMOUNT = rs.getString("OFS_AMOUNT");
                xmlEXCH_RATE = rs.getString("EXCH_RATE");
                xmlVALUE_DT = rs.getString("VALUE_DT");
                xmlNARRATIVE = rs.getString("NARRATIVE");
                xmlNARRATIVE=REPORT_UTILS.replaceCharacter(xmlNARRATIVE); //inlocuiesc caractere speciale
                xmlCHQ_NUMBER = rs.getString("cheque_number");
                xmlaccount_designation = rs.getString("account_designation");
                xmlaccount_designation=REPORT_UTILS.replaceCharacter(xmlaccount_designation); //inlocuiesc caractere speciale
                xmlDETAILS1 = rs.getString("final_details1");
                xmlDETAILS1=REPORT_UTILS.replaceCharacter(xmlDETAILS1); //inlocuiesc caractere speciale
                xmlDETAILS2 = rs.getString("final_details2");
                xmlDETAILS2=REPORT_UTILS.replaceCharacter(xmlDETAILS2); //inlocuiesc caractere speciale
                xmlDETAILS3 = rs.getString("final_details3");
                xmlDETAILS3=REPORT_UTILS.replaceCharacter(xmlDETAILS3); //inlocuiesc caractere speciale
                xmlDETAILS4 = rs.getString("final_details4");
                xmlDETAILS4=REPORT_UTILS.replaceCharacter(xmlDETAILS4); //inlocuiesc caractere speciale
                xmlDETAILS5 = rs.getString("final_details5");
                xmlDETAILS5=REPORT_UTILS.replaceCharacter(xmlDETAILS5); //inlocuiesc caractere speciale
                xmlDETAILS6 = rs.getString("final_details6");
                xmlDETAILS6=REPORT_UTILS.replaceCharacter(xmlDETAILS6); //inlocuiesc caractere speciale
                xmlDETAILS7 = rs.getString("final_details7");
                xmlDETAILS7=REPORT_UTILS.replaceCharacter(xmlDETAILS7); //inlocuiesc caractere speciale
                xmlDETAILS8 = rs.getString("final_details8");
                xmlDETAILS8=REPORT_UTILS.replaceCharacter(xmlDETAILS8); //inlocuiesc caractere speciale
                ac_entry_sr_no = rs.getString("ac_entry_sr_no");
                xmlProduct_code=rs.getString("product_code");

                if(acvw_module==null)acvw_module="";
                if(xmlTRN_REF_NO==null)xmlTRN_REF_NO="";
                if(xmlTRN_CODE==null)xmlTRN_CODE="";
                if(xmlTRN_DT==null)xmlTRN_DT="";
                if(xmlFCY_AMOUNT==null)xmlFCY_AMOUNT="0.00";
                if(auxDRCR_IND==null)auxDRCR_IND="";
                if(xmlTRN_Description==null)xmlTRN_Description="";

                if (xmlCHQ_NUMBER == null) xmlCHQ_NUMBER = "";
                else
                    xmlCHQ_NUMBER = " " + xmlCHQ_NUMBER; //sa il afisez langa TransactionDescription si sa nu imi puna spatiu daca este null
                if (xmlNARRATIVE == null) xmlNARRATIVE = "";
                if (xmlVALUE_DT == null) xmlVALUE_DT = "";
                if (xmlEXCH_RATE == null) xmlEXCH_RATE = "1";
                if (xmlEXCH_RATE.substring(0, 1).equals("."))
                    xmlEXCH_RATE = "0" + xmlEXCH_RATE; //sa nu mai afiseze .23
                if (xmlaccount_designation == null) xmlaccount_designation = "";
                if (xmlOFS_AMOUNT == null) xmlOFS_AMOUNT = "0.00";
                if (xmlOFS_CCY == null) xmlOFS_CCY = "";
                if (xmlTXN_CCY == null) xmlTXN_CCY = "";
                if (xmlDETAILS1 == null) xmlDETAILS1 = "";
                if (xmlDETAILS2 == null) xmlDETAILS2 = "";
                if (xmlDETAILS3 == null) xmlDETAILS3 = "";
                if (xmlDETAILS4 == null) xmlDETAILS4 = "";
                if (xmlDETAILS5 == null) xmlDETAILS5 = "";
                if (xmlDETAILS6 == null) xmlDETAILS6 = "";
                if (xmlDETAILS7 == null) xmlDETAILS7 = "";
                if (xmlDETAILS8 == null) xmlDETAILS8 = "";
                if (ac_entry_sr_no == null) ac_entry_sr_no = "";
                if (xmlProduct_code==null) xmlProduct_code="";

                xmlIndentNumber = 1;
                if(!ac_entry_sr_no.equals("")) {
                    fw.write(String.format("\t\t\t<Transaction>\r\n"));
                    fw.write(String.format("\t\t\t\t<TransactionRefNo>%s - %s</TransactionRefNo>\r\n", xmlTRN_REF_NO, ac_entry_sr_no));
                    fw.write(String.format("\t\t\t\t<TransactionDate>%s</TransactionDate>\r\n", xmlTRN_DT));

                    if (account_type.compareTo("TD") == 0){
                        fw.write(String.format("\t\t\t\t<ValueDate>%s</ValueDate>\r\n", xmlVALUE_DT)); //pentru TD afisez eticheta value_date --CUAT-608
                    } else
                    if (!xmlVALUE_DT.equals(xmlTRN_DT) && !xmlVALUE_DT.equals("")) {
                        fw.write(String.format("\t\t\t\t<ValueDate>%s</ValueDate>\r\n", xmlVALUE_DT));
                    }

                    if (acvw_module.equals("RT")) { // Retail Teller
                        if (xmlEXCH_RATE.equals("1")|| xmlEXCH_RATE.equals("1.0000")) {
                            exchange = 0;
                        } else {
                            if(!xmlProduct_code.equals("FTRQ") || !auxDRCR_IND.equals("C")){
                                fw.write(String.format("\t\t\t\t<ExchangeRate>%s</ExchangeRate>\r\n", xmlEXCH_RATE));
                            }
                            exchange = 1;
                        }

                        if (xmlTRN_CODE.equals("AAT")) {
                            if (auxDRCR_IND.equals("D")) {   //DEBIT
                                fw.write(String.format("\t\t\t\t<ToAccountCurrency>%s</ToAccountCurrency>\r\n", xmlOFS_CCY));
                                fw.write(String.format("\t\t\t\t<TransactionType>%s</TransactionType>\r\n", xmlTRN_CODE));

                                fw.write(String.format("\t\t\t\t<TransactionDescription>%s%s</TransactionDescription>\r\n", xmlTRN_Description, xmlCHQ_NUMBER));
                                //fw.write(String.format("\t\t\t\t<Narrative>%s%s</Narrative>\r\n", xmlaccount_designation, xmlNARRATIVE));
                                xmlIndentNumber = 3;
                            }
                            if (auxDRCR_IND.equals("C")) { //CREDIT
                                fw.write(String.format("\t\t\t\t<FromAccountCurrency>%s</FromAccountCurrency>\r\n", xmlTXN_CCY));
                                fw.write(String.format("\t\t\t\t<TransactionType>%s</TransactionType>\r\n", xmlTRN_CODE));

                                fw.write(String.format("\t\t\t\t<TransactionDescription>%s%s</TransactionDescription>\r\n", xmlTRN_Description, xmlCHQ_NUMBER));
                                //fw.write(String.format("\t\t\t\t<Narrative>%s%s</Narrative>\r\n", xmlaccount_designation, xmlNARRATIVE));
                                xmlIndentNumber = 3;
                            }
                        } else {
                            fw.write(String.format("\t\t\t\t<TransactionType>%s</TransactionType>\r\n", xmlTRN_CODE));
                            if (exchange == 1) {
                                xmlIndentNumber = 3;
                                xmlTRN_DescriptionMAX = xmlTRN_Description;// + "- CURRENCY " + xmlOFS_CCY + "  AMOUNT " + xmlOFS_AMOUNT; --modificat 12.09.2019 pentru CUAT-954
                                fw.write(String.format("\t\t\t\t<TransactionDescription>%s%s</TransactionDescription>\r\n", xmlTRN_DescriptionMAX, xmlCHQ_NUMBER));
                            } else {
                                fw.write(String.format("\t\t\t\t<TransactionDescription>%s%s</TransactionDescription>\r\n", xmlTRN_Description, xmlCHQ_NUMBER));
                                xmlIndentNumber = 2;
                            }
                        }
                    } else {
                        if (!xmlEXCH_RATE.equals("1") && !xmlEXCH_RATE.equals("1.0000") && (!xmlProduct_code.equals("FTRQ") || !auxDRCR_IND.equals("C"))) {
                            fw.write(String.format("\t\t\t\t<ExchangeRate>%s</ExchangeRate>\r\n", xmlEXCH_RATE));
                        }
                        fw.write(String.format("\t\t\t\t<TransactionType>%s</TransactionType>\r\n", xmlTRN_CODE));
                        fw.write(String.format("\t\t\t\t<TransactionDescription>%s%s</TransactionDescription>\r\n", xmlTRN_Description, xmlCHQ_NUMBER));

                        xmlIndentNumber = 2;
                    }
                    if (xmlDETAILS1.compareTo("") != 0) {
                        fw.write(String.format("\t\t\t\t<Details1>%s</Details1>\r\n", xmlDETAILS1));
                    }
                    if (xmlDETAILS2.compareTo("") != 0) {
                        fw.write(String.format("\t\t\t\t<Details2>%s</Details2>\r\n", xmlDETAILS2));
                    }
                    if (xmlDETAILS3.compareTo("") != 0) {
                        fw.write(String.format("\t\t\t\t<Details3>%s</Details3>\r\n", xmlDETAILS3));
                    }
                    if (xmlDETAILS4.compareTo("") != 0) {
                        fw.write(String.format("\t\t\t\t<Details4>%s</Details4>\r\n", xmlDETAILS4));
                    }
                    if (xmlDETAILS5.compareTo("") != 0) {
                        fw.write(String.format("\t\t\t\t<Details5>%s</Details5>\r\n", xmlDETAILS5));
                    }
                    if (xmlDETAILS6.compareTo("") != 0) {
                        fw.write(String.format("\t\t\t\t<Details6>%s</Details6>\r\n", xmlDETAILS6));
                    }
                    if (xmlDETAILS7.compareTo("") != 0) {
                        fw.write(String.format("\t\t\t\t<Details7>%s</Details7>\r\n", xmlDETAILS7));
                    }
                    if (xmlDETAILS8.compareTo("") != 0) {
                        fw.write(String.format("\t\t\t\t<Details8>%s</Details8>\r\n", xmlDETAILS8));
                    }
                    fw.write(String.format("\t\t\t\t<Narrative>%s</Narrative>\r\n", xmlNARRATIVE));

                    if (auxDRCR_IND.equals("D")) {
                        fw.write(String.format("\t\t\t\t<Withdrawals>%s</Withdrawals>\r\n", format_sold.format(Double.valueOf(xmlFCY_AMOUNT))));
                        fw.write(String.format("\t\t\t\t<Deposits></Deposits>\r\n"));
                        sold = sold - Double.valueOf(xmlFCY_AMOUNT);
                    }

                    if (auxDRCR_IND.equals("C")) {
                        fw.write(String.format("\t\t\t\t<Withdrawals></Withdrawals>\r\n"));
                        fw.write(String.format("\t\t\t\t<Deposits>%s</Deposits>\r\n", format_sold.format(Double.valueOf(xmlFCY_AMOUNT))));
                        sold = sold + Double.valueOf(xmlFCY_AMOUNT);
                    }
                    fw.write(String.format("\t\t\t\t<BalanceIn>%s</BalanceIn>\r\n", format_sold.format(sold).replaceAll("^-(?=0(\\.0*)?$)", "")));
                    fw.write(String.format("\t\t\t\t<IndentNumber>%d</IndentNumber>\r\n", xmlIndentNumber));
                    fw.write(String.format("\t\t\t</Transaction>\r\n"));
                    NrTranzactii++;
                }//de la if (ac_entry_sr_no.equals(""))/.... sa nu imi afiseze tagurile daca nu are tranzactii.

            }
            //todo scriem partea de final pentru ultimul statement


            if(stmt_id!=0){//in caz ca nu e nimic in statements sa nu dea null pointer exception
                fw.write(String.format("\t\t\t<Transaction>\r\n"));
                fw.write(String.format("\t\t\t\t<TransactionRefNo></TransactionRefNo>\r\n"));
                fw.write(String.format("\t\t\t\t<TransactionDate>%s</TransactionDate>\r\n", END_DATE));
                fw.write(String.format("\t\t\t\t<TransactionType></TransactionType>\r\n"));
                fw.write(String.format("\t\t\t\t<TransactionDescription>Closing balance</TransactionDescription>\r\n"));
                fw.write(String.format("\t\t\t\t<Withdrawals></Withdrawals>\r\n"));
                fw.write(String.format("\t\t\t\t<Deposits></Deposits>\r\n"));
                fw.write(String.format("\t\t\t\t<BalanceIn>%s</BalanceIn>\r\n", format_sold.format(sold).replaceAll("^-(?=0(\\.0*)?$)", "")));
                fw.write(String.format("\t\t\t\t<IndentNumber>1</IndentNumber>\r\n"));
                fw.write(String.format("\t\t\t</Transaction>\r\n"));
                fw.write(String.format("\t\t</TransactionsList>\r\n"));

                if (account_type.compareTo("TD") != 0) { //nu afisez pentru TD
                    fw.write(String.format("\t\t<TotalWithdrawals>%s</TotalWithdrawals>\r\n", total_dr));
                    fw.write(String.format("\t\t<TotalDeposits>%s</TotalDeposits>\r\n", total_cr));
                }
                fw.write(String.format("\t\t<ClosingBalance>%s</ClosingBalance>\r\n", FINAL_BALANCE));
                fw.write(String.format("\t\t<TermsAndConditionsInMaltese>Terms and Conditions in Maltese.doc</TermsAndConditionsInMaltese>\r\n"));
                fw.write(String.format("\t\t<TermsAndConditionsInEnglish>Terms and Conditions in English.doc</TermsAndConditionsInEnglish>\r\n"));
                fw.write(String.format("\t\t<TotalTransactionNumber>%d</TotalTransactionNumber>\r\n", NrTranzactii));
                fw.write(String.format("\t</Body>\r\n"));
                fw.write(String.format("</Statement>\r\n"));
                fw.write(String.format("</Statements>\r\n"));
                fw.close();
                j++;
            }

            //todo update cu statusul 3 pe ultimul statement
                        /*stmt1 = conn.createStatement();//file name unic gen
                        stmt1.executeUpdate("update bv_statements a set a.bv_status=3 where bv_account_number=" + ACCOUNT_NUMBER + " and bv_file_name='" + OUTPUTFILE + "'");
                        conn.commit();
                        stmt1.close();*/
            if(stmt_id!=0) {//todo new ###
                pstmt.setString(1, "3");
                pstmt.setLong(2, stmt_id);
                pstmt.executeUpdate();
            }
            if (run_type.equals("adhoc") && !ACCOUNT_NUMBER.equals("") ) {//todo UPDATE PROCESS ADHOC
                //todo update proces finalizat
                //todo pentru Adhoc fa update pe procese ca finalizat UPDATE PE PROCESU ALA
                //todo update status proces pidProcess
                pstmtUpdateAdhoc1.setString(1,ACCOUNT_NUMBER);//face status p
                pstmtUpdateAdhoc1.executeUpdate();
                //REPORT_UTILS.updateProcessStatus(idProcessAdhoc, 10, 0,null, conn);//todo update process status, fara eroare
				REPORT_UTILS.updateProcessStatus(id_proces_adhoc, 10, 0,null, conn);//am un singur proces pt adhoc, indiferent cate conturi am //06.08.2020
            }
            datacurenta = REPORT_UTILS.formatdata();
            line = "Info: XML file generation finished: " + OUTPUTFILE + " Transactions:" + NrTranzactii + " " + datacurenta + newLine;
            pwLog.write(line);
            pwLog.flush();
            if (stmt_id != 0) {
                File lastFile = new File(xml_output + "/" + OUTPUTFILE);
                ProgressReporter.generationFileDone(OUTPUTFILE, xml_output, ACCOUNT_NUMBER, NrTranzactii,
                        lastFile.exists() ? lastFile.length() : -1L, j, totalStatements);
            }
            ProgressReporter.generationPhaseDone(j, totalStatements);

            rs.close();
            stmt.close();
            conn.commit();
            if (pstmt != null) pstmt.close();
            if(run_type.equals("adhoc") && pstmtUpdateAdhoc1 != null){
                pstmtUpdateAdhoc1.close();
            }
            //todo LA FINAL INSERT PT CHARGES
            if(stmt_id!=0){
                ProgressReporter.finalizingPhase("Calling insert_stmt_charges");
                datacurenta= REPORT_UTILS.formatdata();
                line="Info: Call function insert_stmt_charges "+datacurenta+newLine;
                pwLog.write(line);
                pwLog.flush();

                String query = "begin ? := insert_stmt_charges(?); end;";
                opstmt =(OracleCallableStatement) conn.prepareCall(query);
                opstmt.registerOutParameter(1,OracleTypes.VARCHAR);
                opstmt.setString(2,"admin");//
                opstmt.executeUpdate();
                String rsp=opstmt.getString(1);
                opstmt.close();

                if("OK".equals(rsp)){
                    datacurenta= REPORT_UTILS.formatdata();
                    line="Info: The statement generated will be charged. "+datacurenta+newLine;
                    pwLog.write(line);
                    pwLog.flush();
                }
                else{
                    datacurenta= REPORT_UTILS.formatdata();
                    line="Error: In insert_stmt_charges "+rsp+" "+datacurenta+newLine;
                    pwLog.write(line);
                    pwLog.flush();
                }
            }
            datacurenta= REPORT_UTILS.formatdata();
            line="Info: XML generation ended at "+datacurenta+newLine;
            pwLog.write(line);
            pwLog.flush();
            //pwLog.close();//commented and moved down because we write in log file all the comments from sh script --CPRD-9637
            //if batch aici il face completat
            //todo marcare proces(pidProcess) batch ca finalizat
            if(run_type.equals("batch")){
				//REPORT_UTILS.packageFiles("XMLBOV",xml_output,"BATCH"); //changed on 15.04.2025 for CPRD-9637
                // Changes for CPRD-9637
                REPORT_UTILS.updateProcessStatus(p.getId(), 5, 0, null, conn);//todo update process status incepe concatenarea
				
				datacurenta= REPORT_UTILS.formatdata();
				System.out.println("Info: FILE PACK FOR XMLBOV HAS STARTED at " + datacurenta);
                category="FOREIGN";

                //call sh script for concatenation ---CPRD-9637
                URL location = XmlBOV.class.getProtectionDomain().getCodeSource().getLocation();
                File codeSource = new File(location.toURI());
                File baseDir = codeSource.isFile() ? codeSource.getParentFile() : codeSource;
                File scriptFile = new File(baseDir, "concatenateCasaStmt.sh");
                if (!scriptFile.exists()) {
                    File scriptsDirCandidate = new File(baseDir, "scripts/concatenateCasaStmt.sh");
                    File parentScriptsCandidate = (baseDir.getParentFile() != null)
                            ? new File(baseDir.getParentFile(), "scripts/concatenateCasaStmt.sh")
                            : null;
                    if (scriptsDirCandidate.exists()) {
                        scriptFile = scriptsDirCandidate;
                    } else if (parentScriptsCandidate != null && parentScriptsCandidate.exists()) {
                        scriptFile = parentScriptsCandidate;
                    }
                }
                scriptPath = scriptFile.getAbsolutePath();
                ProcessBuilder processBuilder = new ProcessBuilder(scriptPath, xml_output, n, category);
                processBuilder.redirectErrorStream(true);

                java.lang.Process process = processBuilder.start();
                try (BufferedReader reader = new BufferedReader(new InputStreamReader(process.getInputStream()))) {
                    String line2;
                    while ((line2 = reader.readLine()) != null) {
                        if (line2.startsWith(ProgressReporter.PREFIX)) {
                            System.out.println(line2);
                        } else {
                            System.out.println(line2);
                            pwLog.write(line2 + newLine);
                            pwLog.flush();
                        }
                    }
                }
                int exitCode = process.waitFor();
				datacurenta = REPORT_UTILS.formatdata();
                System.out.println("Info: Script ended for FOREIGN at "+ datacurenta + newLine + "Info: Script exited with code: " + exitCode);
                pwLog.write("Info: Script ended for FOREIGN at "+ datacurenta + newLine + "Info: Script exited with code: " + exitCode + newLine);
                pwLog.flush();

                category="LOCAL";
                //call sh script for concatenation ---CPRD-9637
                processBuilder = new ProcessBuilder(scriptPath, xml_output, n, category);
                processBuilder.redirectErrorStream(true);

                process = processBuilder.start();
                try (BufferedReader reader = new BufferedReader(new InputStreamReader(process.getInputStream()))) {
                    String line2;
                    while ((line2 = reader.readLine()) != null) {
                        if (line2.startsWith(ProgressReporter.PREFIX)) {
                            System.out.println(line2);
                        } else {
                            System.out.println(line2);
                            pwLog.write(line2 + newLine);
                            pwLog.flush();
                        }
                    }
                }
                exitCode = process.waitFor();
				datacurenta = REPORT_UTILS.formatdata();
                System.out.println("Info: Script ended for LOCAL at " + datacurenta + newLine + "Info: Script exited with code: " + exitCode);
                pwLog.write("Info: Script ended for LOCAL at " + datacurenta + newLine + "Info: Script exited with code: " + exitCode + newLine);
                pwLog.flush();

                datacurenta = REPORT_UTILS.formatdata();
                line = "Info: Concatenation has ended at " + datacurenta + newLine;
				System.out.println("Info: Concatenation has ended at " + datacurenta);
                pwLog.write(line);
                pwLog.flush();
				// end changes for CPRD-9637
				
                REPORT_UTILS.updateProcessStatus(p.getId(), 10, 0,null, conn);//todo update process status, fara eroare
            }
			
            REPORT_UTILS.cleanup(conn,stmt,rs,opstmt);
			pwLog.close(); //CPRD-9637
			System.out.println("Done");

        }catch (Exception e)
        {
            //todo la eroare update proces cu eroare
            //todo update status proces pidProcess
            datacurenta= REPORT_UTILS.formatdata();
            line="Error: "+datacurenta+newLine;
            pwLog.write(line);
            pwLog.write(REPORT_UTILS.getCustomStackTrace(e));
            pwLog.flush();
            //todo Scrie eroarea pentru procesul care trebuie (pid process)
            String errMsg=e.getMessage();
            if(run_type.equals("batch")){
                REPORT_UTILS.updateProcessStatus(p.getId(), 10, 1, errMsg, conn);//face functia commit
            }
            if(run_type.equals("adhoc")&&id_proces_adhoc!=-1){ //idProcessAdhoc!=-1){
                //REPORT_UTILS.updateProcessStatus(idProcessAdhoc, 10, 1, errMsg, conn);//face functia commit
				REPORT_UTILS.updateProcessStatus(id_proces_adhoc, 10, 1, errMsg, conn);
            }
            try {
                conn.rollback();
            } catch (SQLException e1) {
                datacurenta= REPORT_UTILS.formatdata();
                line="Error Rollback: "+datacurenta+newLine;
                pwLog.write(line);
                pwLog.write(REPORT_UTILS.getCustomStackTrace(e1));
                REPORT_UTILS.cleanup(conn,stmt,rs,opstmt);
            }
            pwLog.close();
            REPORT_UTILS.cleanup(conn,stmt,rs,opstmt);
        }
        finally {
            if (rs != null) { try { rs.close(); } catch (SQLException ignored) {} }
            if (rs1 != null) { try { rs1.close(); } catch (SQLException ignored) {} }
            if (stmt != null) { try { stmt.close(); } catch (SQLException ignored) {} }
            if (stmt1 != null) { try { stmt1.close(); } catch (SQLException ignored) {} }
            if (pstmt != null) { try { pstmt.close(); } catch (SQLException ignored) {} }
            if (stmt2 != null) { try { stmt2.close(); } catch (SQLException ignored) {} }
            if (pstmtUpdateAdhoc1 != null) { try { pstmtUpdateAdhoc1.close(); } catch (SQLException ignored) {} }
            if (opstmt != null) { try { opstmt.close(); } catch (SQLException ignored) {} }
            if (conn != null) { try { conn.close(); } catch (SQLException ignored) {} }
        }
    }
}