package CSVREPORTS;

import UTILS.Process;
import UTILS.ProgressReporter;
import UTILS.REPORT_UTILS;
import oracle.jdbc.OracleCallableStatement;
import oracle.jdbc.OracleTypes;
import oracle.jdbc.proxy.annotation.Pre;
import oracle.sql.NUMBER;

import java.io.*;
import java.math.BigDecimal;

import java.nio.channels.FileChannel;
import java.nio.channels.FileLock;
import java.nio.charset.Charset;
import java.sql.*;
import java.text.DateFormat;
import java.text.NumberFormat;
import java.text.SimpleDateFormat;
import java.util.ArrayList;
import java.util.Arrays;
import java.util.Locale;
import java.util.Properties;
import java.nio.ByteBuffer;
import java.nio.channels.FileChannel;
import java.nio.channels.FileLock;
import java.nio.file.Path;
import java.nio.file.Paths;
import java.nio.file.StandardOpenOption;
import java.util.stream.Collectors;

//clasa care genereaza rapoarte feee
//Clasa de fee ( LA EOY Trebuie sa scrie 20 de statements,
/*
modificat 04.11.2019
pentru CUAT-1176
-> sa imi afiseze dobanda acumulata inainte de migrare in sectiunile int_paid si int_earn
-> dobanda o iau din bv_casa_account_set si aici se completeaza o singura data, la insert in tabel.

modificat 11.11.2019
pentru CUAT-1176 -> iau dobanda acumulata inainte de migrare din bv_fees_statements, nu din bv_casa_account_set

modificat 25.11.2019
pentru CUAT-1822 -> sa pun xml-urile adhoc pe aceeasi cale

modificat 26.11.2019
pentru CUAT-1176 si CUAT-2645 -> suma din tabelul icalc -> mai intai fac suma si dupa round la 2 zecimale

modificat 06.04.2020
pentru CUAT-1367 -> am adaugat o variabliba pentru valoarea dr sau cr de pe tag-ul total fees paid
				 -> am luat total_fees_paid cu abs, sa nu se puna numere negative pe extras pe tag-ul total fees paid

modificat 29.04.2020 -> pentru CPRD-1641 -> am pus mai multe zecimale in sectiunile int_paid si int_earn

,odificat 14.05.2020 -> pentru CPRD-1654 -> sa se faca un log pt adhoc pe zi

//CRPD 3190 Modificat 3/16/2021, BigDecimal format...
//CPRD 3137 MODIFICAT 3/24/2021, SERVICE TAG

modificat 30.06.2021 -> pentru CPRD-3190 -> am adaugat o conditie la selecturile pt sectiunile int_earn si int_paid

modificat 21.07.2021 -> pentru CPRD-3190 -> am modificat conditia de mai sus pt sectiunile int_paid si int_earn

modificat 13.09.2021 -> pentru CPRD-3190 -> tagul SERVICE contine un singur tag SERVICE1

modificat 11.10.2021 -> pentru CREQ-407 -> la EOY pun in fisiere separat local/foreign

modificat 10/25/2021 -> CREQ 407 = CREQ 407 + CRPD 4384

modificat 13/12/2021 -> CPRD-4882 -> am inlocut if-urile pe sectiunile int_earn/int_paid cu Double.parseDouble()!=0

modificat 21/12/2021 -> pt mail-ul de la Ricky - Statement of fees issues found with UAT 2 run
issue no 2 (CPRD-4882) -> in sectiunile int_earned/int_paid afisez o singura data 0 pe rate si amount doar daca nu exista alta rata
issue no 3 (CPRD-4910) -> am adaugat pe group by si ude_value la credit interest (sqlIntEarn)

modificat 11/09/2023 -> CREQ-828 - modificare format text adrese
		             -> CPRD-6974 - adaugare solutie oferita de bov pentru afisarea corecta a valorilor de interest

modificat 09/10/2023 -> FCRC-1705 - am tratat si cazul in care adresa este goala

modificat 06/06/2024 -> CPRD-9352 - corectare solutie oferita de bov, selecturile sqlIntPaid si sqlIntEarn

*/
public class FEE_REPORTS {
    public static final String sPathDev = "select pr_valoare2_EN from bv_parametrii where pr_nume='XML_SOF' and pr_valoare1_en='dev'";
    public static final String sPathUat = "select pr_valoare2_EN from bv_parametrii where pr_nume='XML_SOF' and pr_valoare1_en='uat'";
    public static final String sPathProd = "select pr_valoare2_EN from bv_parametrii where pr_nume='XML_SOF' and pr_valoare1_en='prod'";
    public static final String adhoc_PathDev = "select pr_valoare2_EN from bv_parametrii where pr_nume='ADHOC_STATEMENTS_PATH' and pr_valoare1_en='dev'";
    public static final String adhoc_PathUat = "select pr_valoare2_EN from bv_parametrii where pr_nume='ADHOC_STATEMENTS_PATH' and pr_valoare1_en='uat'";
    public static final String adhoc_PathProd = "select pr_valoare2_EN from bv_parametrii where pr_nume='ADHOC_STATEMENTS_PATH' and pr_valoare1_en='prod'";
    private static final String sqlBank = "select pr_valoare1_en from bv_parametrii where pr_nume='BANK_ADDRESS' order by pr_id";
    //statementuri resultate dupa rularea pachetului ( LA EOY o sa fie mai multe )
    private static final String sqlStmt = "select * from (SELECT a.fees_id " +
            " , a.fees_process " +
            " , a.account_number " +
            " , a.branch_code " +
            " , a.status " +
            " , a.fees_file_name " +
            " , a.fees_stmt_number " +
            " , a.cust_no " +
            " , a.ac_desc " +
            " , a.ccy " +
            " , INITCAP(a.cust_address1) as cust_address1 " + //CREQ-828 Doru
            " , INITCAP(a.cust_address2) as cust_address2 " + //CREQ-828 Doru
            " , INITCAP(a.cust_address3) as cust_address3 " + //CREQ-828 Doru
            " , INITCAP(a.cust_address4) as cust_address4 " + //CREQ-828 Doru
            " , UPPER(a.cust_address5) as  cust_address5" +   //CREQ-828 Doru
            " , INITCAP(a.cust_address6) as cust_address6 " + //CREQ-828 Doru 
            " , a.iban_ac_no " +
            " , to_char(a.date_from,'dd-mm-yyyy') as date_from " +
            " , to_char(a.date_to,'dd-mm-yyyy') as date_to " +
            " , to_char(a.stmt_date,'dd-mm-yyyy') as stmt_date " +
            " , trim(to_char(abs(a.total_fees_paid),'999999999999999990.99')) as total_fees " + //modificat 06.04.2020 pentru CPRD-1367 -> am pus abs sa nu se afiseze -valoare pe total fee paid
            " , case when a.total_fees_paid >= 0 then 'DR' else 'CR' end as total_fee_paid_sign" + ///adaugat 06.04.2020 pentru CPRD-1367 --> se facea verificarea pe eticheta
            " , trim(to_char(a.total_interest_paid,'999999999999999990.99')) as total_interest_paid " +
            " , trim(to_char(a.total_interest_earned,'999999999999999990.99')) as total_interest_earned " +
            " , a.created_by " +
            " , a.date_created " +
            " , a.STMT_DEL_METHOD " +
            " , a.account_name " +
            " , a.int_earn_not_applicable_flag " +
            " , a.int_paid_not_applicable_flag " +
            " , trim(rtrim(to_char(a.dr_interest_rt, 'FM999999999999990.9999999999'), '.')) as dr_interest_rt " +
            " , trim(rtrim(to_char(a.cr_interest_rt_t1, 'FM999999999999990.9999999999'), '.')) as cr_interest_rt_t1 " +
            " , trim(rtrim(to_char(a.cr_interest_rt_t2, 'FM999999999999990.9999999999'), '.')) as cr_interest_rt_t2 " +
            " , trim(rtrim(to_char(a.cr_interest_rt_t3, 'FM999999999999990.9999999999'), '.')) as cr_interest_rt_t3 " +
            " , trim(rtrim(to_char(a.cr_interest_rt_t4, 'FM999999999999990.9999999999'), '.')) as cr_interest_rt_t4 " +
            " , trim(to_char(a.MGR_ACCRUED_CR_INTRT,'999999999999999990.9999')) as MGR_ACCRUED_CR_INTRT " +
            " , trim(to_char(a.MGR_ACCRUED_DR_INTRT,'999999999999999990.9999')) as MGR_ACCRUED_DR_INTRT " +
            " , a.dr_prod_desc " +
            " , a.cr_prod_desc " +
            " , t.product_description " +
            " , t.trn_desc " +
            " , t.unit_fee " +
            " , t.cate " +
            " , trim(to_char(t.amount,'99999999999999990.99'))  total " +
            " , t.fee_heading " +
            " , case when upper(trim(cust_address6))='MALTA' then 'LOCAL' else 'FOREIGN' end lf " +//adaugat 11.10.2021 -> creq-407
            " FROM BV_FEES_STATEMENTS a " +
            " left join (" +
            " select ac_no, product_description, trn_desc,trn_code,unit_fee,fee_heading, drcr_ind, count(*) as cate,sum(amount) as amount" +
            " from stg_fees_transactions " +
            " group by ac_no, product_description, trn_desc,trn_code,unit_fee,fee_heading, drcr_ind) t " +
            " on (a.account_number=t.ac_no) " +
            " WHERE a.status=1" +
            //" ORDER BY a.branch_code, a.account_number, t.fee_heading, t.product_description, t.trn_desc";
            " ) ORDER BY lf, branch_code, account_number, fee_heading, product_description, trn_desc";
    private static final int pr_type = 10;
    private static String newLine = "\r\n";

    public static void main(String[] args) {

        //todo Scrierea la EOY difera trebuie 2000 extrase per fisier
        boolean isEOY = false;

        NumberFormat format_sold = NumberFormat.getInstance(Locale.US);
        format_sold.setMaximumFractionDigits(2);
        format_sold.setMinimumFractionDigits(2);

        //Logging
        String line = "";
        String datacurenta = REPORT_UTILS.formatdata();
        PrintWriter pwLog = null;
        String filePath = "";
        String pnumelog = "";

        //Other data
        ArrayList<String> bank_address = new ArrayList<>();
        String pschema_name = "";
        String bic_code = "";
        int nrStatements = 0;//numar de statements facute de clasa

        boolean exista_tranzactie = false;
        boolean sume_zero = false;

        //Database
        Statement stmt = null;
        ResultSet rs = null;
        OracleCallableStatement pstmt = null;
        Connection connection = null;
        Properties properties = null;//properietati conexiune
        PreparedStatement stmt2 = null, stmt3 = null, stmt4 = null;
        ResultSet rs2 = null, rs3 = null, rs4 = null;

        String runType = "";//TEST SAU GSIT
        String ptip = ""; //adhoc sau batch
        long processId = -1;//poate sa ii dea id-ul de proces sau nu
        ArrayList<Process> procese = new ArrayList<>();//procesul de rulat sau procesele(La adhoc)

        //File lock
        RandomAccessFile raf = null;
        FileChannel fc = null;
        FileLock fl = null;

        pnumelog = "/u01/file_exchange/bovasig/XmlOutput/LOGS/" + "FEES_adhoc_" + REPORT_UTILS.codData() + ".log";//REPORT_UTILS.currentDateLogName() + ".log";
        if (args.length >= 1) {
            runType = args[0];//todo GSIT SAU TEST
            if (runType.equals("GSIT")) {
                pnumelog = "/u01/file_exchange/bovasig/XmlOutput/LOGS/" + "FEES_adhoc_" + REPORT_UTILS.codData() + ".log";//REPORT_UTILS.currentDateLogName() + ".log";
            }
        } else {
            System.out.println("NOT ENOUGHT INPUT ARGUMENTS");
            return;
        }
        if (args.length >= 2) {
            ptip = args[1];//todo batch sau adhoc
        } else {
            System.out.println("NOT ENOUGHT INPUT ARGUMENTS");
            return;
        }
        if (ptip.equals("batch")) {
            pnumelog = "/u01/file_exchange/bovasig/XmlOutput/LOGS/" + "FEES_EOD_" + REPORT_UTILS.currentDateLogName() + ".log";
        }

        //todo processId dat => apelat de process handler
        if (args.length >= 3) {//optional id (ramane -1 , sau ce e dat )
            if (args[2] != null) {
                try {
                    processId = Long.parseLong(args[2]);
                    System.out.println("STARTED RUNNING FEE PROCESS:" + processId);//daca nu il da, rulat manual => pun functii de luat aici

                } catch (Exception e) {
                    System.out.println("NO PROCESS ID GIVEN TO FEE_REPORTS");
                }
            }
        } else {
            System.out.println("NO PROCESS ID GIVEN TO FEE_REPORTS");
        }
        //todo creare fisier log
        try {
            line = "Info: " + "Fee statements started:" + " " + datacurenta + newLine;
            FileWriter fwLog = new FileWriter(pnumelog, true);
            pwLog = new PrintWriter(fwLog);
            //pwLog.write(line);
            //pwLog.flush();
        } catch (IOException e) {
            e.printStackTrace();
        }
        //todo parsare xml
        datacurenta = REPORT_UTILS.formatdata();
        //pwLog.write("Info: Parsing initaplicbovasig.xml " + " " + datacurenta + newLine);
        //pwLog.flush();
        line = line + "Info: Parsing initaplicbovasig.xml " + " " + datacurenta + newLine;
        try {
            if (runType.equals("GSIT")) {
                properties = REPORT_UTILS.parseInitXml("../initaplicbovasig_gsit.xml");
            } else if (runType.equals("TEST")) {
                properties = REPORT_UTILS.parseInitXml("../initaplicbovasig_test.xml");
            } else if (runType.equals("DEV")) {
                properties = REPORT_UTILS.parseInitXml("../initaplicbovasig_dev.xml");
            }
        } catch (Exception e) {
            datacurenta = REPORT_UTILS.formatdata();
            pwLog.write(line + "Error: couldn't parse the initaplicbovasig.xml file " + datacurenta + newLine);
            pwLog.write(REPORT_UTILS.getCustomStackTrace(e));
            pwLog.flush();
            pwLog.close();
            return;
        }
        //todo database connection
        datacurenta = REPORT_UTILS.formatdata();
        //pwLog.write("Info: Connecting to database " + " " + datacurenta + newLine);
        //pwLog.flush();
        line = line + "Info: Connecting to database " + " " + datacurenta + newLine;
        try {
            connection = REPORT_UTILS.getDatabaseConnection(properties.get("database").toString(), properties.get("username").toString(), properties.get("password").toString(), properties.get("ip").toString(), properties.get("port").toString());
        } catch (Exception e) { ///SQLException
            datacurenta = REPORT_UTILS.formatdata();
            pwLog.write(line + "Error: Connecting to Oracle database " + datacurenta + newLine);
            pwLog.write(REPORT_UTILS.getCustomStackTrace(e));
            pwLog.flush();
            pwLog.close();
            REPORT_UTILS.cleanup(connection, stmt, rs, pstmt);
            return;
        }
        //todo nu mai au rost system.out scrie in log acum
        datacurenta = REPORT_UTILS.formatdata();
        //pwLog.write("Info: Getting File_Path " + " " + datacurenta + newLine);
        //pwLog.flush();
        line = line + "Info: Getting File_Path " + " " + datacurenta + newLine;
        //todo get file path
        try {
            stmt = connection.createStatement();
            if (ptip.equals("batch")) {
                if (properties.get("systemtype").toString().equals("dev")) {
                    rs = stmt.executeQuery(sPathDev);
                } else if (properties.get("systemtype").toString().equals("uat")) {
                    rs = stmt.executeQuery(sPathUat);
                } else if (properties.get("systemtype").toString().equals("prod")) {
                    rs = stmt.executeQuery(sPathProd);
                }
            } else {//sunt pe adhoc
                if (properties.get("systemtype").toString().equals("dev")) {
                    rs = stmt.executeQuery(adhoc_PathDev);
                } else if (properties.get("systemtype").toString().equals("uat")) {
                    rs = stmt.executeQuery(adhoc_PathUat);
                } else if (properties.get("systemtype").toString().equals("prod")) {
                    rs = stmt.executeQuery(adhoc_PathProd);
                }
            }
            filePath = "";
            while (rs.next()) {
                filePath = rs.getString(1);
            }

            stmt.close();
            rs.close();
        } catch (SQLException e) {
            datacurenta = REPORT_UTILS.formatdata();
            pwLog.write(line + "Error: Getting File_Path " + datacurenta + newLine);
            pwLog.write(REPORT_UTILS.getCustomStackTrace(e));
            pwLog.flush();
            pwLog.close();
            REPORT_UTILS.cleanup(connection, stmt, rs, pstmt);
            return;
        }

        datacurenta = REPORT_UTILS.formatdata();
        //pwLog.write("Info: File_Path: " +filePath+ " " + datacurenta + newLine);
        // pwLog.flush();
        line = line + "Info: File_Path: " + filePath + " " + datacurenta + newLine;

        //todo select schema de folosit
        datacurenta = REPORT_UTILS.formatdata();
        //pwLog.write("Info: Reading schema name started  "+datacurenta+newLine);
        //pwLog.flush();
        line = line + "Info: Reading schema name started  " + datacurenta + newLine;
        try {
            pschema_name = REPORT_UTILS.getSchemaName(connection);
        } catch (Exception e) {
            datacurenta = REPORT_UTILS.formatdata();
            pwLog.write(line + "Error: Getting Schema Name " + datacurenta + newLine);
            pwLog.write(REPORT_UTILS.getCustomStackTrace(e));
            pwLog.flush();
            pwLog.close();
            REPORT_UTILS.cleanup(connection, stmt, rs, pstmt);
            return;
        }
        try { //bank address
            bank_address = new ArrayList<>();
            stmt = connection.createStatement();
            rs = stmt.executeQuery(sqlBank);
            while (rs.next()) {
                bank_address.add(rs.getString("pr_valoare1_en"));
            }
            rs.close();
            stmt.close();
        } catch (Exception e) {
            datacurenta = REPORT_UTILS.formatdata();
            pwLog.write(line + "Error: Getting Bank address " + datacurenta + newLine);
            pwLog.write(REPORT_UTILS.getCustomStackTrace(e));
            pwLog.flush();
            pwLog.close();
            REPORT_UTILS.cleanup(connection, stmt, rs, pstmt);
            return;
        }
        try {
            String sqlBIC = "select clearing_bank_code from " + pschema_name + ".STTM_BRANCH where branch_code='300' ";
            stmt = connection.createStatement();
            rs = stmt.executeQuery(sqlBIC);
            while (rs.next()) {
                bic_code = rs.getString("clearing_bank_code");
                if (bic_code == null) bic_code = "";
            }
            rs.close();
            stmt.close();
        } catch (Exception e) {
            datacurenta = REPORT_UTILS.formatdata();
            pwLog.write(line + "Error: Getting BIC code " + datacurenta + newLine);
            pwLog.write(REPORT_UTILS.getCustomStackTrace(e));
            pwLog.flush();
            pwLog.close();
            REPORT_UTILS.cleanup(connection, stmt, rs, pstmt);
            return;
        }
        //todo creare folder sof
        datacurenta = REPORT_UTILS.formatdata();
        line = line + "Info: " + "Creating " + filePath + " folder started. " + datacurenta + newLine;
        //pwLog.write(line);
        //pwLog.flush();
		/*if(ptip.equals("adhoc")){
			filePath=filePath+"SOF/";
		}*/
        if ((new File(filePath)).exists()) {
            datacurenta = REPORT_UTILS.formatdata();
            line = line + "Info: " + filePath + " folder exist. " + datacurenta + newLine;
            //pwLog.write(line);
            //pwLog.flush();
        } else {
            (new File(filePath)).mkdirs();
            datacurenta = REPORT_UTILS.formatdata();
            line = line + "Info: " + "Creating " + filePath + " folder finished. " + datacurenta + newLine;
            //pwLog.write(line);
            //pwLog.flush();
        }

        if (!(new File(filePath)).exists()) {
            //nu a putut sa faca fisierul
            datacurenta = REPORT_UTILS.formatdata();
            line = line + "Error: Couldn't create " + filePath + " folder. " + datacurenta + newLine;
            pwLog.write(line);
            pwLog.flush();
            pwLog.close();
            return;
        }

        //todo setez vectorul de procese pentru rulat //la batch va fi un proces, la adhoc pot fi mai multe
        if (ptip.equals("adhoc")) {

            boolean avem_conturi = false;
            //trbeuie sa verificam conturile din tabel
            String sqlAdhoc = "select cust_ac_no from " + pschema_name + ".sttm_cust_sof_custom t where t.status = 'U' AND t.auth_stat ='A' and t.record_stat = 'O' and t.print_mode='I' ";// and cust_ac_no in ('40022696957','50000018327')";
            try {
                stmt = connection.createStatement();
                rs = stmt.executeQuery(sqlAdhoc);
                while (rs.next()) {

                    if (!avem_conturi) {//verific daca s-a rulat is_eod doar la prima bucla
                        //verific daca s-a rulat is_eod pentru data bancara (prev_ank_date din fcbov) ---> adaugat pe 30.10.2019
                        String sql_eod_done = " select case when count(*)>0 then 'true' else 'false' end as ready from (" +
                                " select * from bv_run_log " +
                                " where lg_bank_date =(select prev_working_day from " + pschema_name + ".sttm_dates " + //iau prev_bank_date pentru sucursala din bovsecurity (head office branch code)
                                " where branch_code =301) " + // nvl((select ho_branch_code from bovsecurity.bv_system_parameters where type='FCUBE'),301) "+ //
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
                                pwLog.write(line + "Error: is_eod not run for current bank date! " + datacurenta + newLine);
                                pwLog.flush();
                                pwLog.close();
                                return;
                            }
                        } catch (Exception e) {
                            datacurenta = REPORT_UTILS.formatdata();
                            pwLog.write(line + "Error: Couldn't determin is_eod is done " + datacurenta + newLine);
                            pwLog.flush();
                            pwLog.close();
                            return;
                        }
                    }
                    avem_conturi = true;
                    procese.add(insertAdhocProcess(connection, rs.getString(1)));//inserez procesul
                    //fac statusul W pe tabela lor
                    PreparedStatement pstm = connection.prepareStatement("Update " + pschema_name + ".sttm_cust_sof_custom t set t.status='W' where cust_ac_no=? and t.status = 'U' AND t.auth_stat ='A' and t.record_stat = 'O' and t.print_mode='I'");
                    pstm.setString(1, rs.getString(1));
                    pstm.executeUpdate();
                    connection.commit();
                    pstm.close();
                }
            } catch (Exception e) {
                datacurenta = REPORT_UTILS.formatdata();
                pwLog.write(line + "Error: Insert process adhoc " + datacurenta + newLine);
                pwLog.write(REPORT_UTILS.getCustomStackTrace(e));
                pwLog.flush();
                pwLog.close();
                REPORT_UTILS.cleanup(connection, stmt, rs, pstmt);
                return;
            }
            if (procese.size() == 0) {
                File file = new File(pnumelog);
                pwLog.close();
                //System.out.println(pnumelog);
                //file.delete();
                if (file.length() == 0) {
                    file.delete();
                } //daca e gol atunci il sterg
                return;
            }
            pwLog.write(line); //daca am ajuns aici, sunt pe adhoc si am conturi --> scriu in log
            pwLog.flush();
        } else {//pentru batch
            pwLog.write(line); //daca am ajuns aici, sunt pe batch  --> scriu in log
            pwLog.flush();
            //todo LA UN MOMENT DAT POATE FI DOAR UN PROCES CU STATUS 3 IN TABEL
            try {
                Process batchProc = REPORT_UTILS.getProcessToRun(connection, pr_type, processId);
                if (batchProc == null) {
                    throw new Exception("There are no processes to run right now");
                }
                procese.add(batchProc);
                //todo DACA ESTE PROCES BATCH CU REASION EOY
                System.out.println("Procesul=" + procese.get(0).toString());
                if (procese.get(0).getReason().equals("EOY")) {
                    isEOY = true;
                }
                //todo ia ultimul process de rulat(TOCMAIN CEL INTRODUS DE PROCEDURA CARE RULEAZA LA EOD)
            } catch (Exception e) {
                datacurenta = REPORT_UTILS.formatdata();
                pwLog.write("Error: " + datacurenta + newLine);
                pwLog.write(REPORT_UTILS.getCustomStackTrace(e));
                pwLog.flush();
                pwLog.close();
                REPORT_UTILS.cleanup(connection, stmt, rs, pstmt);
                return;
            }
        }


        if (ptip.equals("batch")) {
            //de creat folder cu data bancara
            DateFormat dfAnLunaZi = new SimpleDateFormat("yyyyMMdd");
            String datacurentaAnLunaZi = dfAnLunaZi.format(new java.util.Date());
            String bank_date = "";
            try {
                bank_date = REPORT_UTILS.getPrevBankDate(connection, pschema_name);
            } catch (Exception e) {
                datacurenta = REPORT_UTILS.formatdata();
                line = "Error: " + "Getting bank date " + datacurenta + newLine;
                pwLog.write(line);
                pwLog.flush();
                bank_date = "null";
            }
            System.out.println(filePath);
            if (!isEOY) {
                filePath = filePath + datacurentaAnLunaZi + "_" + bank_date + "/";
                REPORT_UTILS.create_folder(filePath);//creez folderul cu data curenta_data bancara
                REPORT_UTILS.create_folder(filePath + "ByPost/");
                REPORT_UTILS.create_folder(filePath + "InternetBanking/");
                REPORT_UTILS.create_folder(filePath + "DeliveryToBank/");
                REPORT_UTILS.create_folder(filePath + "NoPrinting/");
                REPORT_UTILS.create_folder(filePath + "XML/");
            } else {
                filePath = filePath + datacurentaAnLunaZi + "_EOY" + (Integer.valueOf(procese.get(0).getBankDate().substring(0, 4)) - 1);//REPORT_UTILS.getPrevYear(connection, processId);
                REPORT_UTILS.create_folder(filePath);//creez folderul pentru EOY
            }
            //todo file path pana in bank_date/ sau Adhoc/
        }
        //todo FISIERUL IN CARE SCRIE ( SE RECREAZA PT FIECARE STATEMENT SAU SCRIE CU APPEND)
        File outputFile = null;
        //todo ori un proces ori mai multe adhoc
        for (Process pr : procese) {

            try {
                //todo PENTRU FIECARE PROCES GASIT CU STATUS 1(TOATE CELE ADHOC, SAU BATCH CU ID_PROCESS DAT) Ruleaza pachet
                if (pr.getStatus().equals("1")) {
                    String querry = "begin ? := fee_statements_pkg.accounts_set(?); end;";//face status 3
                    pstmt = null;
                    pstmt = (OracleCallableStatement) connection.prepareCall(querry);
                    pstmt.registerOutParameter(1, OracleTypes.VARCHAR);
                    pstmt.setNUMBER(2, new NUMBER(pr.getId()));
                    pstmt.registerOutParameter(2, OracleTypes.NUMBER);
                    pstmt.executeUpdate();

                    String peroare = pstmt.getString(1);
                    if (peroare != null && peroare.compareTo("OK") != 0) {//face pachetul statusul 10 la proces daca apare o eroare la rularea pachetului
                        datacurenta = REPORT_UTILS.formatdata();
                        pwLog.write("Error: In fee_statements_pkg.accounts_set, process id: " + pr.getId() + ", account number: " + pr.getContadhoc() + " :" + peroare + " " + datacurenta + newLine);
                        pwLog.flush();
                        //pwLog.close();
                        //REPORT_UTILS.cleanup(connection,stmt,rs,pstmt);
                        //return;
                        if (ptip.equals("adhoc")) {//fac statusul E pe tabela lor ca nu am putut rula pachetul
                            PreparedStatement pstm = connection.prepareStatement("Update " + pschema_name + ".sttm_cust_sof_custom t set t.status='E' where cust_ac_no=? and t.status = 'W' AND t.auth_stat ='A' and t.record_stat = 'O' and t.print_mode='I'");
                            pstm.setString(1, pr.getContadhoc());
                            pstm.executeUpdate();
                            connection.commit();
                            pstm.close();
                        }
                    } else {
                        //todo Succes pachet 1
                        datacurenta = REPORT_UTILS.formatdata();
                        pwLog.write("Info: Executed fee_statements_pkg.accounts_set, process id: " + pr.getId() + ", account number: " + pr.getContadhoc() + ",  " + datacurenta + newLine);
                        pwLog.flush();
                        //commit se face in pachet
                        pr.setStatus("3");//setez statusul 3 daca pachetul returneaza OK
                    }
                    pstmt.close();
                }//END apelare pachet


                if (pr.getStatus().equals("3")) {//ori s-a rulat pachetul cu OK la adhoc, ori pachetul a fost rulat in is_eod si statusul este 3
                    //todo se genereaza extrasul
                    REPORT_UTILS.updateProcessStatus(pr.getId(), 4, 0, null, connection);//pun statusul 4 la proces
                    //todo Generare extrase
                    ////////////////////////
                    int totalFeeStatements = -1;
                    try (Statement countStmt = connection.createStatement();
                         ResultSet countRs = countStmt.executeQuery("select count(*) from (" + sqlStmt + ")")) {
                        if (countRs.next()) {
                            totalFeeStatements = countRs.getInt(1);
                        }
                    } catch (SQLException ignored) {
                        totalFeeStatements = -1;
                    }
                    int completedFeeFiles = 0;
                    ProgressReporter.generationPhaseStart(totalFeeStatements, filePath);
                    stmt = connection.createStatement();
                    rs = stmt.executeQuery(sqlStmt);
                    boolean are_statement = false;

                    String stmt_ac_no_prec = "";
                    String stmt_brn_code_prec = "";

                    String account_number = "";
                    String file_name = "";
                    String ac_desc = "";
                    String cust_address1 = "";
                    String cust_address2 = "";
                    String cust_address3 = "";
                    String cust_address4 = "";
                    String cust_address5 = "";
                    String cust_address6 = "";
                    String iban = "";
                    String date_from = "";
                    String date_to = "";
                    String stmt_date = "";
                    String ccy = "";
                    String total_fees_paid = "";
                    String total_fee_paid_sign = "";
                    String total_interest_paid = "";
                    String total_interest_earned = "";
                    String STMT_DEL_METHOD = "";
                    String account_name = "";
                    String fees_stmt_number = "";
                    String dr_interest_rt = "";
                    String cr_interest_rt_t1 = "";
                    String cr_interest_rt_t2 = "";
                    String cr_interest_rt_t3 = "";
                    String cr_interest_rt_t4 = "";
                    String dr_prod_desc = "";
                    String cr_prod_desc = "";
                    String branch_code = "";

                    String mgr_int_cr = "0.0000";
                    String mgr_int_dr = "0.0000";

                    String section_name = "";
                    String product_desc = "";
                    String total = "";
                    String fee = "";
                    String trn_desc = "";
                    String times = "";

                    String prev_section_name = "";
                    String prev_product_desc = "null";

                    String int_earn_not_applicable_flag = "";
                    String int_paid_not_applicable_flag = "";

                    String sql_bv_casa = "";
                    String local_foreign = "";
                    String local_foreign_prev = "";

                    long fees_id = -1;

                    while (rs.next()) {//todo WHILE NO 1: PARCURGE STATEMENTS

                        are_statement = true;//pentru adhoc, sa setez E (eroare) daca pachetul nu a inserat contul in bv_fee_statement

                        account_number = rs.getString("account_number");
                        branch_code = rs.getString("branch_code");

                        if (!stmt_ac_no_prec.equals(account_number)) {
                            //daca se schimba statement
                            if (!stmt_ac_no_prec.equals("")) {
                                //daca nu e prima rulare, inchid statementul anterior

                                if (!section_name.equals("")) {
                                    //TODO NOU
                                    //fc.write(str_to_bb(String.format("\t\t\t</SERVICE>\r\n"),Charset.defaultCharset()));
                                    fc.write(str_to_bb(String.format("\t\t</SECTION>\r\n"), Charset.defaultCharset()));

                                }
                                fc.write(str_to_bb(String.format("\t</sof>\r\n"), Charset.defaultCharset()));


                                fc.write(str_to_bb(String.format("\t<int_paid>\r\n"), Charset.defaultCharset()));


                               /* String sqlIntPaid = "select branch_code, " +
                                        " account_number, " +
                                        " product_description, " +
                                        " ude_id, " +
                                        " trim(to_char(ude_value,'99999999999999990.99')) as rate, " +
                                        " trim(to_char(sum(total_stmt_interest),'99999999999999990.99')) suma " +
                                        " from stg_fee_interests i inner join " + pschema_name + ".cstm_product t on prod=product_code " +//" + pschema_name + ".ictb_icalc_stmt_ee_cu
                                        " where ude_id like 'DR%' " +
                                        " and account_number=? " +
                                        //" and i.to_dt between to_date(?,'dd-mm-yyyy') and to_date(?,'dd-mm-yyyy') "+ //value_date between ...
                                        " group by branch_code, account_number,product_description,ude_id,ude_value " +
                                        " order by ude_id";
										*/

							/*String sqlIntPaid = "select i.brn, " +
								   " i.acc, " +
									" t.product_description, " +
									" i.ude_id, " +
									" trim(to_char(i.ude_value,'99999999999999990.99')) as rate, " +
									" case when substr(i.result,1,1)='.' then '0' else '' end || SUBSTR(i.result,1,INSTR(i.result,'.'))|| SUBSTR(i.result,INSTR(i.result,'.')+1, 6)  as suma " +
									//" i.result " + // trim(to_char(result, '99999999999999990.99')) as suma //result este varchar
									" from ( select *  from ( " +
									" select row_number() over (partition by acc, value_date order by ude_value desc) rn,t.* " +
									" from " + pschema_name + ".ictb_icalc_stmt_ee_cu t " +
									" where UDE_ID like 'DR%' " +
									" )where rn=1 "+
									" )i " +
									" inner join " + pschema_name + ".cstm_product t on i.prod=t.product_code " +
								   " where i.acc=? " +
								  // " and from_dt >=to_date(?,'dd-mm-yyyy') and to_dt<=to_date(?,'dd-mm-yyyy') " + //modificat 09.09.2019
								    " and to_dt between to_date(?,'dd-mm-yyyy')-1 and to_date(?,'dd-mm-yyyy') " +
									" order by value_date";
							*/
                                //modificat 02.10.2019 -- pentru CUAT-1176
                                //modificat sql int_paid si int_earn 30.10.2019 --> am adaugat to_number si round la sum(result)
                                String sqlIntPaid = "select i.brn, " +
                                        " i.acc, " +
                                        " t.product_description, " +
                                        //" i.ude_id, " +
                                        " trim(rtrim(to_char(i.ude_value, 'FM999999999999990.9999999999'), '.')) as rate, " +
                                        //" case when substr(i.result,1,1)='.' then '0' else '' end || SUBSTR(i.result,1,INSTR(i.result,'.'))|| SUBSTR(i.result,INSTR(i.result,'.')+1, 2)  as suma " +
                                        " trim(to_char(i.suma_result,'99999999999999990.9999')) as suma " + //modificat 29.04.2020 pentru CPRD-1641
                                        " from ( " +
                                        //" 	select sum(round(to_number(case when substr(result,1,1)='.' then '0' else '' end || SUBSTR(result,1,INSTR(result,'.'))|| SUBSTR(result,INSTR(result,'.')+1, 10)),2)) as result " +
                                        " 	select round(sum(to_number(case when substr(result,1,1)='.' then '0' else '' end || SUBSTR(result,1,INSTR(result,'.'))|| SUBSTR(result,INSTR(result,'.')+1, 10))),4) as suma_result " + //modificat 29.04.2020, am pus round(suma,4)
                                        "   , acc, brn, prod, ude_value  " +
                                        " 	from ( " +
                                        " 		select row_number() over (partition by acc, value_date order by ude_value desc) rn,t.* " +
                                        " 		from " + pschema_name + ".ictb_icalc_stmt_ee_cu t " +
                                        " 		where UDE_ID like 'DR%' " +
                                        " 		and t.brn = decode ((select count(DISTINCT BRN) from " + pschema_name + ".ictb_icalc_stmt_ee_cu " + //adaugat 30.06.2021 pentru CPRD-3190
                                        "							where acc =t.acc AND PROD = T.PROD AND TO_DT=T.TO_DT " + //modificat VALUE_DATE=T.VALUE_DATE CPRD-9352 // --modificat 21.07.2021 - CPRD-3190 ---FROM_DT=T.FROM_DT AND TO_DT=T.TO_DT
                                        "							group by acc,PROD,TO_DT) " + // --modificat 21.07.2021 - CPRD-3190 ---FROM_DT,TO_DT) "+ //adaugat 30.06.2021 pentru CPRD-3190
                                        "							,1,T.brn,(SELECT distinct AC_BRANCH " + // CPRD-6974 Doru //+ stmt_brn_code_prec +"' ) "+ //adaugat 30.06.2021 pentru CPRD-3190
                                        " FROM " + pschema_name + ".ACVW_ALL_AC_ENTRIES " +
                                        " WHERE AC_NO = ACC " +
                                        " AND MODULE = 'IC' " +
                                        " AND EVENT = 'ILIQ' " +
                                        " AND SUBSTR(TRN_rEF_NO, 4, 4) = T.PROD " +
                                        " AND VALUE_DT = TO_DT + 1) ) " +  //---stmt_brn_code_prec ) "+ //adaugat 30.06.2021 pentru CPRD-3190
                                        " 	)where rn=1 " +
                                        " 	and to_dt between to_date(?,'dd-mm-yyyy') and to_date(?,'dd-mm-yyyy') " +
                                        " 	group by acc,brn,prod ,ude_value" +
                                        " )i " +
                                        " inner join " + pschema_name + ".cstm_product t on i.prod=t.product_code " +
                                        " where i.acc=? order by i.ude_value desc"; //am ordonat desc dupa ude_value sa afisez o singura data zero sau deloc

                                stmt2 = connection.prepareStatement(sqlIntPaid);

                                stmt2.setString(1, date_from);
                                stmt2.setString(2, date_to);
                                stmt2.setString(3, stmt_ac_no_prec);

                                exista_tranzactie = false;
                                rs2 = stmt2.executeQuery();
                                while (rs2.next()) {
                                    String dr_int_rt = rs2.getString("rate");
                                    String dr_int_amt = rs2.getString("suma");
                                    String prod = rs2.getString("product_description");
                                    prod = REPORT_UTILS.replaceCharacter(prod); //inlocuiesc caractere speciale

                                    if (dr_int_rt == null) dr_int_rt = "0.00";
                                    if (dr_int_amt == null) dr_int_amt = "0.0000";
                                    if (prod == null) prod = "";
                                    sume_zero = false;

                                    if (!exista_tranzactie) {
                                        //dr_int_amt = String.valueOf(Double.valueOf(dr_int_amt) + Double.valueOf(mgr_int_dr)); //la prima bucla adauga 0 sau cat este la primul extras/extrasul in care este <>0
                                        //CRPD 3190 Modificat 3/16/2021
                                        //dr_int_amt = new BigDecimal(String.valueOf(Double.valueOf(dr_int_amt) + Double.valueOf(mgr_int_dr))).stripTrailingZeros().toPlainString();
                                        BigDecimal bd = new BigDecimal(String.valueOf(Double.valueOf(dr_int_amt) + Double.valueOf(mgr_int_dr)));
                                        bd = bd.setScale(4, BigDecimal.ROUND_UP); //maxim 4 zecimale
                                        dr_int_amt = bd.stripTrailingZeros().toPlainString();
                                    }
                                    if (Double.parseDouble(dr_int_rt) == 0 && Double.parseDouble(dr_int_amt) == 0) {
                                        sume_zero = true;
                                    }
                                    if (sume_zero == false || exista_tranzactie == false) { //scriu daca sumele sunt diferite de zero sau un singur zero
                                        fc.write(str_to_bb(String.format("\t\t<service1 NAME=\"%s\">\r\n", prod), Charset.defaultCharset()));
                                        fc.write(str_to_bb(String.format("\t\t\t<fee>%s%s</fee>\r\n", dr_int_rt, "%"), Charset.defaultCharset()));
                                        fc.write(str_to_bb(String.format("\t\t\t<amount>DR %s %s</amount>\r\n", dr_int_amt, ccy), Charset.defaultCharset()));//modificat 29.04.2020 -->era: format_sold.format(Double.valueOf(dr_int_amt))
                                        fc.write(str_to_bb(String.format("\t\t</service1>\r\n"), Charset.defaultCharset()));
                                    }
                                    exista_tranzactie = true;
                                }
                                rs2.close();
                                stmt2.close();

                                if (exista_tranzactie == false) { //daca nu am tranzactii, atunci verific daca am ceva pe col mea
                                    //afisez daca gasesc ceva pe coloanele noi

                                    if (Double.parseDouble(dr_interest_rt) != 0) { ///!dr_interest_rt.equals("0.00")
                                        fc.write(str_to_bb(String.format("\t\t<service1 NAME=\"%s\">\r\n", dr_prod_desc), Charset.defaultCharset()));
                                        fc.write(str_to_bb(String.format("\t\t\t<fee>%s%s</fee>\r\n", dr_interest_rt, "%"), Charset.defaultCharset()));
                                        fc.write(str_to_bb(String.format("\t\t\t<amount>DR %s %s</amount>\r\n", mgr_int_dr, ccy), Charset.defaultCharset()));//la stmt_number=1 si mrg_int_dr<>0 atunci se va afisa, altfel va fi 0.
                                        fc.write(str_to_bb(String.format("\t\t</service1>\r\n"), Charset.defaultCharset()));
                                    } else if (Double.parseDouble(mgr_int_dr) != 0) { ///!mgr_int_dr.equals("0.0000")
                                        fc.write(str_to_bb(String.format("\t\t<service1 NAME=\"%s\">\r\n", "Migration"), Charset.defaultCharset()));
                                        fc.write(str_to_bb(String.format("\t\t\t<fee>%s%s</fee>\r\n", "0.00", "%"), Charset.defaultCharset()));
                                        fc.write(str_to_bb(String.format("\t\t\t<amount>DR %s %s</amount>\r\n", mgr_int_dr, ccy), Charset.defaultCharset()));//la stmt_number=1 si mrg_int_dr<>0 atunci se va afisa, altfel va fi 0.
                                        fc.write(str_to_bb(String.format("\t\t</service1>\r\n"), Charset.defaultCharset()));
                                    }
                                }

                                fc.write(str_to_bb(String.format("\t</int_paid>\r\n"), Charset.defaultCharset()));


                                fc.write(str_to_bb(String.format("\t<int_earn>\r\n"), Charset.defaultCharset()));

                                /*String sqlIntEarn = "select branch_code, " +
                                        " account_number, " +
                                        " product_description, " +
                                        " ude_id, " +
                                        " trim(to_char(ude_value,'99999999999999990.99')) as rate, " +
                                        " trim(to_char(sum(total_stmt_interest),'99999999999999990.99')) suma " +
                                        " from stg_fee_interests i inner join " + pschema_name + ".cstm_product t on prod=product_code " + //" + pschema_name + ".ictb_icalc_stmt_ee_cu
                                        " where ude_id like 'CR%' " +
                                        " and account_number=? " +
                                        //" and i.to_dt between to_date(?,'dd-mm-yyyy') and to_date(?,'dd-mm-yyyy') "+ //value_date between ...
                                        " group by branch_code, account_number,product_description,ude_id,ude_value " +
                                        " order by ude_id";
										*/
                                //modificat 05.09.2019 --CUAT-406
							/*String sqlIntEarn = "select i.brn, " +
								   " i.acc, " +
									" t.product_description, " +
									" i.ude_id, " +
									" trim(to_char(i.ude_value,'99999999999999990.99')) as rate, " +
									" case when substr(i.result,1,1)='.' then '0' else '' end || SUBSTR(i.result,1,INSTR(i.result,'.'))|| SUBSTR(i.result,INSTR(i.result,'.')+1, 2)  as suma " +
									//" i.result " + // trim(to_char(result, '99999999999999990.99')) as suma //result este varchar
									" from ( select *  from ( " +
									" select row_number() over (partition by acc, value_date order by ude_value desc) rn,t.* " +
									" from " + pschema_name + ".ictb_icalc_stmt_ee_cu t " +
									" where UDE_ID like 'CR%' " +
									" )where rn=1 "+
									" )i " +
									" inner join " + pschema_name + ".cstm_product t on i.prod=t.product_code " +
								   " where i.acc=? " +
								   " and from_dt >=to_date(?,'dd-mm-yyyy') and to_dt<=to_date(?,'dd-mm-yyyy') " +
									" order by value_date";*/

                                String sqlIntEarn = "select i.brn, " + //modificat 21.12.2021 - CPRD-4910 - am adaugat pe group by si ude_value
                                        " i.acc, " +
                                        " t.product_description, " +
                                        " i.ude_id, " +
                                        " trim(rtrim(to_char(i.ude_value, 'FM999999999999990.9999999999'), '.')) as rate, " +
                                        //" case when substr(i.suma,1,1)='.' then '0' else '' end || SUBSTR(i.suma,1,INSTR(i.suma,'.'))|| SUBSTR(i.suma,INSTR(i.suma,'.')+1, 2)  as suma  " +
                                        " trim(to_char(i.suma_round,'99999999999999990.9999')) as suma " + //modificat 29.04.2020 pentru CPRD-1641
                                        " from ( select * from ( " +
                                        " select row_number() over (partition by acc,to_dt,ude_id,ude_value order by ude_value desc ) rn,round(t.suma,4) as suma_round ,t.* from ( " + //modificat 29.04.2020 -> round(suma,4)
                                        //" select sum(round(to_number(case when substr(result,1,1)='.' then '0' else '' end || SUBSTR(result,1,INSTR(result,'.'))|| SUBSTR(result,INSTR(result,'.')+1, 10)),2)) " +
                                        " select sum(to_number(case when substr(result,1,1)='.' then '0' else '' end || SUBSTR(result,1,INSTR(result,'.'))|| SUBSTR(result,INSTR(result,'.')+1, 10))) " +
                                        " over (partition by acc,to_dt,ude_id,ude_value order by to_dt) as suma,t.* " +
                                        " from  " + pschema_name + ".ictb_icalc_stmt_ee_cu t " +
                                        " where  ude_id like 'CR%' " +
                                        " 		and t.brn = decode ((select count(DISTINCT BRN) from " + pschema_name + ".ictb_icalc_stmt_ee_cu " + //adaugat 30.06.2021 pentru CPRD-3190
                                        "							where acc =t.acc AND PROD = T.PROD AND TO_DT=T.TO_DT " + //modificat VALUE_DATE=T.VALUE_DATE CPRD-9352 // modificat 21.07.2021 - CPRD-3190 --FROM_DT=T.FROM_DT AND TO_DT=T.TO_DT
                                        "							group by acc,PROD,TO_DT) " + // modificat 21.07.2021 - CPRD-3190 --FROM_DT,TO_DT) "+ //adaugat 30.06.2021 pentru CPRD-3190
                                        "							,1,T.brn,(SELECT distinct AC_BRANCH " +  //CPRD-6974 Doru //+ stmt_brn_code_prec +"' ) "+ //adaugat 30.06.2021 pentru CPRD-3190
                                        " FROM " + pschema_name + ".ACVW_ALL_AC_ENTRIES " +
                                        " WHERE AC_NO = ACC" +
                                        "  AND MODULE = 'IC'" +
                                        " AND EVENT = 'ILIQ'" +
                                        " AND SUBSTR(TRN_rEF_NO, 4, 4) = T.PROD" +
                                        " AND VALUE_DT = TO_DT + 1) ) " +
                                        " )t  ) where rn=1 " +
                                        " )i " +
                                        " inner join " + pschema_name + ".cstm_product t on i.prod=t.product_code " +
                                        " where i.acc=? " +
                                        //" and from_dt >=to_date(?,'dd-mm-yyyy') and to_dt<=to_date(?,'dd-mm-yyyy') " +//modificat 09.09.2019
                                        " and to_dt between to_date(?,'dd-mm-yyyy') and to_date(?,'dd-mm-yyyy') " +
                                        " order by i.ude_value desc, value_date"; //modificat 21.12.2021 am ordonat desc dupa ude_value sa afisez o singura data zero sau deloc


                                stmt2 = connection.prepareStatement(sqlIntEarn);
                                stmt2.setString(1, stmt_ac_no_prec);
                                stmt2.setString(2, date_from);
                                stmt2.setString(3, date_to);

                                rs2 = stmt2.executeQuery();
                                exista_tranzactie = false;
                                while (rs2.next()) {
                                    String cr_int_rt = rs2.getString("rate");
                                    String cr_int_amt = rs2.getString("suma");
                                    String prod = rs2.getString("product_description");
                                    prod = REPORT_UTILS.replaceCharacter(prod); //inlocuiesc caractere speciale

                                    if (cr_int_rt == null) cr_int_rt = "0.00";
                                    if (cr_int_amt == null) cr_int_amt = "0.0000";
                                    if (prod == null) prod = "";
                                    sume_zero = false;

                                    if (!exista_tranzactie) {
                                        //cr_int_amt = String.valueOf(Double.valueOf(cr_int_amt) + Double.valueOf(mgr_int_cr)); //la prima bucla adauga 0 sau cat este la primul extras
                                        //CRPD 3190 Modificat 3/16/2021
                                        //cr_int_amt = new BigDecimal(String.valueOf(Double.valueOf(cr_int_amt) + Double.valueOf(mgr_int_cr))).stripTrailingZeros().toPlainString();
                                        BigDecimal bd = new BigDecimal(String.valueOf(Double.valueOf(cr_int_amt) + Double.valueOf(mgr_int_cr)));
                                        bd = bd.setScale(4, BigDecimal.ROUND_UP); //maxim 4 zecimale
                                        cr_int_amt = bd.stripTrailingZeros().toPlainString();
                                    }
                                    if (Double.parseDouble(cr_int_rt) == 0 && Double.parseDouble(cr_int_amt) == 0) {
                                        sume_zero = true;
                                    }
                                    if (sume_zero == false || exista_tranzactie == false) { //scriu daca sumele sunt diferite de zero sau un singur zero
                                        fc.write(str_to_bb(String.format("\t\t<service1 NAME=\"%s\">\r\n", prod), Charset.defaultCharset()));
                                        fc.write(str_to_bb(String.format("\t\t\t<fee>%s%s</fee>\r\n", cr_int_rt, "%"), Charset.defaultCharset()));
                                        fc.write(str_to_bb(String.format("\t\t\t<amount>CR %s %s</amount>\r\n", cr_int_amt, ccy), Charset.defaultCharset()));// modificat 29.04.2020 --era: format_sold.format(Double.valueOf(cr_int_amt))
                                        fc.write(str_to_bb(String.format("\t\t</service1>\r\n"), Charset.defaultCharset()));
                                    }
                                    exista_tranzactie = true;
                                }
                                rs2.close();
                                stmt2.close();

                                if (exista_tranzactie == false) { //daca nu am tranzactii, atunci verific daca am ceva pe col mea
                                    //afisez daca gasesc ceva pe coloanele noi
                                    if (Double.parseDouble(cr_interest_rt_t1) != 0) { //!cr_interest_rt_t1.equals("0.00")
                                        fc.write(str_to_bb(String.format("\t\t<service1 NAME=\"%s\">\r\n", cr_prod_desc), Charset.defaultCharset()));
                                        fc.write(str_to_bb(String.format("\t\t\t<fee>%s%s</fee>\r\n", cr_interest_rt_t1, "%"), Charset.defaultCharset()));
                                        fc.write(str_to_bb(String.format("\t\t\t<amount>CR %s %s</amount>\r\n", mgr_int_cr, ccy), Charset.defaultCharset())); //pe T1 afisez dobanda acumulata daca sunt pe primul extras si are dobanda inainte de migrare, altfel e 0
                                        fc.write(str_to_bb(String.format("\t\t</service1>\r\n"), Charset.defaultCharset()));
                                    } else if (Double.parseDouble(mgr_int_cr) != 0) { ///!mgr_int_cr.equals("0.0000")
                                        fc.write(str_to_bb(String.format("\t\t<service1 NAME=\"%s\">\r\n", "Migration"), Charset.defaultCharset()));
                                        fc.write(str_to_bb(String.format("\t\t\t<fee>%s%s</fee>\r\n", "0.00", "%"), Charset.defaultCharset()));
                                        fc.write(str_to_bb(String.format("\t\t\t<amount>CR %s %s</amount>\r\n", mgr_int_cr, ccy), Charset.defaultCharset())); //pe T1 afisez dobanda acumulata daca sunt pe primul extras si are dobanda inainte de migrare, altfel e 0
                                        fc.write(str_to_bb(String.format("\t\t</service1>\r\n"), Charset.defaultCharset()));
                                    }

                                    if (Double.parseDouble(cr_interest_rt_t2) != 0) { ///!cr_interest_rt_t2.equals("0.00")
                                        fc.write(str_to_bb(String.format("\t\t<service1 NAME=\"%s\">\r\n", cr_prod_desc), Charset.defaultCharset()));
                                        fc.write(str_to_bb(String.format("\t\t\t<fee>%s%s</fee>\r\n", cr_interest_rt_t2, "%"), Charset.defaultCharset()));
                                        fc.write(str_to_bb(String.format("\t\t\t<amount>CR 0.00 %s</amount>\r\n", ccy), Charset.defaultCharset()));
                                        fc.write(str_to_bb(String.format("\t\t</service1>\r\n"), Charset.defaultCharset()));
                                    }
                                    if (Double.parseDouble(cr_interest_rt_t3) != 0) { //!cr_interest_rt_t3.equals("0.00")
                                        fc.write(str_to_bb(String.format("\t\t<service1 NAME=\"%s\">\r\n", cr_prod_desc), Charset.defaultCharset()));
                                        fc.write(str_to_bb(String.format("\t\t\t<fee>%s%s</fee>\r\n", cr_interest_rt_t3, "%"), Charset.defaultCharset()));
                                        fc.write(str_to_bb(String.format("\t\t\t<amount>CR 0.00 %s</amount>\r\n", ccy), Charset.defaultCharset()));
                                        fc.write(str_to_bb(String.format("\t\t</service1>\r\n"), Charset.defaultCharset()));
                                    }
                                    if (Double.parseDouble(cr_interest_rt_t4) != 0) { ///!cr_interest_rt_t4.equals("0.00")
                                        fc.write(str_to_bb(String.format("\t\t<service1 NAME=\"%s\">\r\n", cr_prod_desc), Charset.defaultCharset()));
                                        fc.write(str_to_bb(String.format("\t\t\t<fee>%s%s</fee>\r\n", cr_interest_rt_t4, "%"), Charset.defaultCharset()));
                                        fc.write(str_to_bb(String.format("\t\t\t<amount>CR 0.00 %s</amount>\r\n", ccy), Charset.defaultCharset()));
                                        fc.write(str_to_bb(String.format("\t\t</service1>\r\n"), Charset.defaultCharset()));
                                    }
                                }

                                fc.write(str_to_bb(String.format("\t</int_earn>\r\n"), Charset.defaultCharset()));

                                fc.write(str_to_bb(String.format("\t<add_info>\r\n"), Charset.defaultCharset()));
                                fc.write(str_to_bb(String.format("\t\t<add_information>Additional information</add_information>\r\n"), Charset.defaultCharset()));
                                fc.write(str_to_bb(String.format("\t\t<add_information2>Additional info</add_information2>\r\n"), Charset.defaultCharset()));
                                fc.write(str_to_bb(String.format("\t</add_info>\r\n"), Charset.defaultCharset()));


                                fc.write(str_to_bb(String.format("</doc>\r\n"), Charset.defaultCharset()));
                                if (isEOY == false) {
                                    fc.write(str_to_bb(String.format("</Statements>\r\n"), Charset.defaultCharset()));//CHG
                                }

                                if (!isEOY) {
                                    try (PreparedStatement updStmt = connection.prepareStatement("update bv_fees_statements a set a.status=3 where status=2 and fees_id=?")) {
                                        updStmt.setLong(1, fees_id);
                                        updStmt.executeUpdate();
                                    }
                                    connection.commit();
                                }
                                nrStatements++;
                                if (!isEOY) {
                                    if (!(fl == null)) {
                                        fl.release();//unlock file
                                    }
                                    if (!(raf == null)) {
                                        raf.close();
                                    }
                                    if (!(fc == null)) {
                                        fc.close();
                                    }
                                }
                            }
                            stmt_ac_no_prec = account_number;
                            stmt_brn_code_prec = branch_code;
                            prev_section_name = "";//resetam
                            prev_product_desc = "null";

                            file_name = rs.getString("fees_file_name");
                            ac_desc = rs.getString("ac_desc");
                            ac_desc = REPORT_UTILS.replaceCharacter(ac_desc); //inlocuiesc caractere speciale
                            cust_address1 = rs.getString("cust_address1");
                            if (cust_address1 == null || cust_address1 == "") { //FCRC-1705 Doru
                                cust_address1 = "";
                            }
                            cust_address1 = REPORT_UTILS.replaceCharacter(cust_address1); //inlocuiesc caractere speciale


                            cust_address2 = rs.getString("cust_address2");
                            if (cust_address2 == null || cust_address2 == "") { //FCRC-1705 Doru
                                cust_address2 = "";
                            }
                            cust_address2 = REPORT_UTILS.replaceCharacter(cust_address2); //inlocuiesc caractere speciale


                            cust_address3 = rs.getString("cust_address3");
                            if (cust_address3 == null || cust_address3 == "") { //FCRC-1705 Doru
                                cust_address3 = "";
                            }
                            cust_address3 = REPORT_UTILS.replaceCharacter(cust_address3); //inlocuiesc caractere speciale


                            cust_address4 = rs.getString("cust_address4");

                            if (cust_address4 == null || cust_address4 == "") { //FCRC-1705 Doru
                                cust_address4 = "";
                            }
                            cust_address4 = REPORT_UTILS.replaceCharacter(cust_address4); //inlocuiesc caractere speciale

                            cust_address5 = rs.getString("cust_address5");
                            if (cust_address5 == null || cust_address5 == "") { //FCRC-1705 Doru
                                cust_address5 = "";
                            }
                            cust_address5 = REPORT_UTILS.replaceCharacter(cust_address5);

                            cust_address6 = rs.getString("cust_address6");
                            if (cust_address6 == null || cust_address6 == "") { //FCRC-1705 Doru
                                cust_address6 = "";
                            }
                            cust_address6 = REPORT_UTILS.replaceCharacter(cust_address6); //inlocuiesc caractere speciale
                            iban = rs.getString("iban_ac_no");
                            date_from = rs.getString("date_from");
                            date_to = rs.getString("date_to");
                            stmt_date = rs.getString("stmt_date");
                            ccy = rs.getString("ccy");
                            total_fees_paid = rs.getString("total_fees");
                            total_fee_paid_sign = rs.getString("total_fee_paid_sign");
                            total_interest_paid = rs.getString("total_interest_paid");
                            total_interest_earned = rs.getString("total_interest_earned");
                            STMT_DEL_METHOD = rs.getString("STMT_DEL_METHOD");
                            account_name = rs.getString("account_name");
                            account_name = REPORT_UTILS.replaceCharacter(account_name); //inlocuiesc caractere speciale
                            fees_stmt_number = rs.getString("fees_stmt_number");
                            fees_id = rs.getLong("fees_id");

                            dr_interest_rt = rs.getString("dr_interest_rt");
                            cr_interest_rt_t1 = rs.getString("cr_interest_rt_t1");
                            cr_interest_rt_t2 = rs.getString("cr_interest_rt_t2");
                            cr_interest_rt_t3 = rs.getString("cr_interest_rt_t3");
                            cr_interest_rt_t4 = rs.getString("cr_interest_rt_t4");
                            dr_prod_desc = rs.getString("dr_prod_desc");
                            dr_prod_desc = REPORT_UTILS.replaceCharacter(dr_prod_desc); //inlocuiesc caractere speciale
                            cr_prod_desc = rs.getString("cr_prod_desc");
                            cr_prod_desc = REPORT_UTILS.replaceCharacter(cr_prod_desc); //inlocuiesc caractere speciale

                            int_earn_not_applicable_flag = rs.getString("int_earn_not_applicable_flag");
                            int_paid_not_applicable_flag = rs.getString("int_paid_not_applicable_flag");

                            mgr_int_cr = rs.getString("MGR_ACCRUED_CR_INTRT");
                            mgr_int_dr = rs.getString("MGR_ACCRUED_DR_INTRT");

                            local_foreign = rs.getString("lf"); //adaugat 11.10.2021 - creq-407

                            if (mgr_int_cr == null) mgr_int_cr = "0.0000";
                            if (mgr_int_dr == null) mgr_int_dr = "0.0000";

                            if (account_number == null) account_number = "";
                            if (branch_code == null) branch_code = "";
                            if (file_name == null) file_name = "";
                            if (ac_desc == null) ac_desc = "";
                            if (cust_address1 == null) cust_address1 = "";
                            if (cust_address2 == null) cust_address2 = "";
                            if (cust_address3 == null) cust_address3 = "";
                            if (cust_address4 == null) cust_address4 = "";
                            if (cust_address5 == null) cust_address5 = "";
                            if (cust_address6 == null) cust_address6 = "";
                            if (iban == null) iban = "";
                            if (date_from == null) date_from = "";
                            if (date_to == null) date_to = "";
                            if (stmt_date == null) stmt_date = "";
                            if (total_fees_paid == null) total_fees_paid = "0.00";
                            if (ccy == null) ccy = "";
                            if (total_interest_paid == null) total_interest_paid = "0.00";
                            if (total_interest_earned == null) total_interest_earned = "0.00";
                            if (STMT_DEL_METHOD == null) STMT_DEL_METHOD = "";
                            if (account_name == null) account_name = "";
                            if (fees_stmt_number == null) fees_stmt_number = "0";
                            if (int_earn_not_applicable_flag == null) int_earn_not_applicable_flag = "N";
                            if (int_paid_not_applicable_flag == null) int_paid_not_applicable_flag = "N";

                            if (dr_interest_rt == null) dr_interest_rt = "0.00";
                            if (cr_interest_rt_t1 == null) cr_interest_rt_t1 = "0.00";
                            if (cr_interest_rt_t2 == null) cr_interest_rt_t2 = "0.00";
                            if (cr_interest_rt_t3 == null) cr_interest_rt_t3 = "0.00";
                            if (cr_interest_rt_t4 == null) cr_interest_rt_t4 = "0.00";
                            if (dr_prod_desc == null) dr_prod_desc = "";
                            if (cr_prod_desc == null) cr_prod_desc = "";


                            switch (STMT_DEL_METHOD) {
                                case "P":
                                    STMT_DEL_METHOD = "ByPost";
                                    break;
                                case "I":
                                    STMT_DEL_METHOD = "InternetBanking";
                                    break;
                                case "D":
                                    STMT_DEL_METHOD = "DeliveryToBank";
                                    break;
                                case "N":
                                    STMT_DEL_METHOD = "NoPrinting";
                                    break;
                                default:
                                    STMT_DEL_METHOD = "XML";
                                    break;
                            }
                            if (!isEOY) {
                                try (PreparedStatement updStmt = connection.prepareStatement("update bv_fees_statements a set a.status=2 where status=1 and fees_id=?")) {
                                    updStmt.setLong(1, fees_id);
                                    updStmt.executeUpdate();
                                }
                                connection.commit();
                            }

                            if (ptip.equals("adhoc")) {
                                outputFile = new File(filePath, file_name);//todo creaza new file (un fisier per cont)
                                ProgressReporter.generationFileStart(outputFile.getName(), filePath, account_number, completedFeeFiles, totalFeeStatements);
                                raf = new RandomAccessFile(outputFile, "rw");
                                fc = raf.getChannel();
                                fl = fc.tryLock();
                            } else {
                                if (isEOY) {
                                    if (nrStatements % 2000 == 0 || nrStatements == 0 || !local_foreign.equals(local_foreign_prev)) {//Creaza fisier din 2000 in 2000 si la prima rulare

                                        if (raf != null) {//inchide fisierul precedent
                                            fc.write(str_to_bb(String.format("</Statements>\r\n"), Charset.defaultCharset()));//schimbat 1/12/2021
                                            //#### TODO TAG ROOT INCHIDERE
                                            if (!(fl == null)) {
                                                fl.release();//unlock file
                                            }
                                            if (!(raf == null)) {
                                                raf.close();
                                            }
                                            if (!(fc == null)) {
                                                fc.close();
                                            }
                                        }
                                        outputFile = new File(filePath + "/", "SOFF_" + local_foreign + "_" + REPORT_UTILS.currentDateFileName() + "_" + REPORT_UTILS.currentDateLogName() + ".xml");//schimbat 1/21/2021 SOFP20201231
                                        raf = new RandomAccessFile(outputFile, "rw");
                                        fc = raf.getChannel();
                                        fl = fc.tryLock();//lock file
                                        nrStatements = 0;
                                    }
                                    if (outputFile != null) {
                                        ProgressReporter.generationFileStart(outputFile.getName(), filePath, account_number, completedFeeFiles, totalFeeStatements);
                                    }

                                    //o sa scrie cu append
                                } else {
                                    //todo UN FISIER PER CONT ( EOD)
                                    outputFile = new File(filePath + STMT_DEL_METHOD + "/", file_name);//todo creaza new file (un fisier per cont)
                                    ProgressReporter.generationFileStart(STMT_DEL_METHOD + "/" + file_name, filePath, account_number, completedFeeFiles, totalFeeStatements);
                                    raf = new RandomAccessFile(outputFile, "rw");
                                    fc = raf.getChannel();
                                    fl = fc.tryLock();
                                }
                            }
                            //scrie detaliile de inceput pt statement

                            if (isEOY && nrStatements == 0) {//sa nu scrie la fiecare document asta
                                fc.write(str_to_bb(String.format("<?xml version=\"1.0\" encoding=\"UTF-8\" standalone=\"yes\"?>\r\n"), Charset.defaultCharset()));
                                fc.write(str_to_bb(String.format("<Statements>\r\n"), Charset.defaultCharset()));//schimbat 1/12/2021
                            }
                            local_foreign_prev = local_foreign; //adaugat 11.10.2021 - creq-407
                            if (!isEOY) {
                                fc.write(str_to_bb(String.format("<?xml version=\"1.0\" encoding=\"UTF-8\" standalone=\"yes\"?>\r\n"), Charset.defaultCharset()));
                            }
                            if (isEOY == false) {
                                fc.write(str_to_bb(String.format("<Statements>\r\n"), Charset.defaultCharset()));//CHG
                            }
                            fc.write(str_to_bb(String.format("<doc>\r\n"), Charset.defaultCharset()));

                            //bank address
                            fc.write(str_to_bb(String.format("\t<bank>\r\n"), Charset.defaultCharset()));

                            fc.write(str_to_bb(String.format("\t\t<BANK_NAME>%s</BANK_NAME>\r\n", REPORT_UTILS.replaceCharacter(bank_address.get(0))), Charset.defaultCharset()));
                            fc.write(str_to_bb(String.format("\t\t<BANK_ADDRESS_1>%s</BANK_ADDRESS_1>\r\n", REPORT_UTILS.replaceCharacter(bank_address.get(1))), Charset.defaultCharset()));
                            fc.write(str_to_bb(String.format("\t\t<BANK_ADDRESS_2>%s, %s</BANK_ADDRESS_2>\r\n", REPORT_UTILS.replaceCharacter(bank_address.get(2)), REPORT_UTILS.replaceCharacter(bank_address.get(3))), Charset.defaultCharset()));


                            fc.write(str_to_bb(String.format("\t\t<BANK_ADDRESS_3>Registration Number:  C 2833 </BANK_ADDRESS_3>\r\n"), Charset.defaultCharset()));//Registration Number:  C 2833
                            fc.write(str_to_bb(String.format("\t</bank>\r\n"), Charset.defaultCharset()));

                            fc.write(str_to_bb(String.format("\t<customer>\r\n"), Charset.defaultCharset()));
                            fc.write(str_to_bb(String.format("\t\t<CLIENT_NAME>%s</CLIENT_NAME>\r\n", ac_desc), Charset.defaultCharset()));
                            fc.write(str_to_bb(String.format("\t\t<CLIENT_ADDRESS_1>%s</CLIENT_ADDRESS_1>\r\n", cust_address1), Charset.defaultCharset()));
                            fc.write(str_to_bb(String.format("\t\t<CLIENT_ADDRESS_2>%s</CLIENT_ADDRESS_2>\r\n", cust_address2), Charset.defaultCharset()));
                            fc.write(str_to_bb(String.format("\t\t<CLIENT_ADDRESS_3>%s</CLIENT_ADDRESS_3>\r\n", cust_address3), Charset.defaultCharset()));
                            fc.write(str_to_bb(String.format("\t\t<CLIENT_ADDRESS_4>%s</CLIENT_ADDRESS_4>\r\n", cust_address4), Charset.defaultCharset()));
                            fc.write(str_to_bb(String.format("\t\t<CLIENT_ADDRESS_5>%s</CLIENT_ADDRESS_5>\r\n", cust_address5), Charset.defaultCharset()));
                            fc.write(str_to_bb(String.format("\t\t<CLIENT_ADDRESS_6>%s</CLIENT_ADDRESS_6>\r\n", cust_address6), Charset.defaultCharset()));
                            fc.write(str_to_bb(String.format("\t</customer>\r\n"), Charset.defaultCharset()));

                            fc.write(str_to_bb(String.format("\t<account>\r\n"), Charset.defaultCharset()));
                            fc.write(str_to_bb(String.format("\t\t<ACCOUNT>%s</ACCOUNT>\r\n", account_name), Charset.defaultCharset())); //account_number));//Payment_Account_Name, account_number sau account_class???
                            fc.write(str_to_bb(String.format("\t\t<ACCOUNT_IDENT_1>%s</ACCOUNT_IDENT_1>\r\n", bic_code), Charset.defaultCharset()));//BIC_Code
                            fc.write(str_to_bb(String.format("\t\t<ACCOUNT_IDENT_2>%s</ACCOUNT_IDENT_2>\r\n", iban), Charset.defaultCharset()));
                            fc.write(str_to_bb(String.format("\t\t<PERIOD>From %s to %s</PERIOD>\r\n", date_from, date_to), Charset.defaultCharset()));
                            fc.write(str_to_bb(String.format("\t\t<FROM_DATE>%s</FROM_DATE>\r\n", date_from), Charset.defaultCharset()));
                            fc.write(str_to_bb(String.format("\t\t<END_PERIOD>%s</END_PERIOD>\r\n", date_to), Charset.defaultCharset()));
                            datacurenta = REPORT_UTILS.formatdata();
                            fc.write(str_to_bb(String.format("\t\t<PRODUCTION_DATE>%s</PRODUCTION_DATE>\r\n", datacurenta), Charset.defaultCharset()));
                            fc.write(str_to_bb(String.format("\t\t<BATCH_DATE>%s</BATCH_DATE>\r\n", stmt_date), Charset.defaultCharset()));
                            fc.write(str_to_bb(String.format("\t\t<ID>%s</ID>\r\n", fees_stmt_number), Charset.defaultCharset()));
                            fc.write(str_to_bb(String.format("\t\t<STMT_DEL_METHOD>%s</STMT_DEL_METHOD>\r\n", STMT_DEL_METHOD), Charset.defaultCharset()));
                            fc.write(str_to_bb(String.format("\t</account>\r\n"), Charset.defaultCharset()));

                            fc.write(str_to_bb(String.format("\t<bullet>\r\n"), Charset.defaultCharset()));
                            fc.write(str_to_bb(String.format("\t\t<BULLET_1>This document provides you with an overview of all the fees for services linked to your payment account during the period shown above.</BULLET_1>\r\n"), Charset.defaultCharset()));
                            fc.write(str_to_bb(String.format("\t\t<BULLET_2>It also informs you about any interest you may have paid or earned during this time.</BULLET_2>\r\n"), Charset.defaultCharset()));
                            fc.write(str_to_bb(String.format("\t\t<BULLET_3>Information on individual transactions and account balance can be found on your account statements.</BULLET_3>\r\n"), Charset.defaultCharset()));
                            fc.write(str_to_bb(String.format("\t</bullet>\r\n"), Charset.defaultCharset()));

                            fc.write(str_to_bb(String.format("\t<summary>\r\n"), Charset.defaultCharset()));
                            //fc.write(str_to_bb();();(String.format("\t\t<TOTFEEPAID>%s %s</TOTFEEPAID>\r\n", (Double.valueOf(total_fees_paid),Charset.defaultCharset())>=0)? "DR "+total_fees_paid: "CR "+total_fees_paid, ccy)); //----> modificat 06.04.2020 pentru CPRD-1367
                            fc.write(str_to_bb(String.format("\t\t<TOTFEEPAID>%s %s</TOTFEEPAID>\r\n", total_fee_paid_sign + " " + total_fees_paid, ccy), Charset.defaultCharset()));

                            if (int_paid_not_applicable_flag.equals("Y")) {
                                fc.write(str_to_bb(String.format("\t\t<TOTIINTERESTPAID>interest not applicable</TOTIINTERESTPAID>\r\n"), Charset.defaultCharset()));//CREQ-828 Doru
                            } else {
                                fc.write(str_to_bb(String.format("\t\t<TOTIINTERESTPAID>%s %s</TOTIINTERESTPAID>\r\n", "DR " + total_interest_paid, ccy), Charset.defaultCharset()));
                            }
                            if (int_earn_not_applicable_flag.equals("Y")) {
                                fc.write(str_to_bb(String.format("\t\t<TOTIINTERESTEARNED>interest not applicable</TOTIINTERESTEARNED>\r\n"), Charset.defaultCharset()));//CREQ-828 Doru
                            } else {
                                fc.write(str_to_bb(String.format("\t\t<TOTIINTERESTEARNED>%s %s</TOTIINTERESTEARNED>\r\n", "CR " + total_interest_earned, ccy), Charset.defaultCharset()));
                            }

                            fc.write(str_to_bb(String.format("\t</summary>\r\n"), Charset.defaultCharset()));

                            fc.write(str_to_bb(String.format("\t<sof>\r\n"), Charset.defaultCharset()));

                        }

                        //tranzactiile din sof
                        section_name = rs.getString("fee_heading");
                        section_name = REPORT_UTILS.replaceCharacter(section_name); //inlocuiesc caractere speciale
                        product_desc = rs.getString("product_description");
                        product_desc = REPORT_UTILS.replaceCharacter(product_desc); //inlocuiesc caractere speciale
                        total = rs.getString("total");
                        fee = rs.getString("unit_fee");
                        fee = REPORT_UTILS.replaceCharacter(fee); //inlocuiesc caractere speciale
                        trn_desc = rs.getString("trn_desc");
                        trn_desc = REPORT_UTILS.replaceCharacter(trn_desc); //inlocuiesc caractere speciale
                        times = rs.getString("cate");

                        if (section_name == null) section_name = "";
                        if (product_desc == null) product_desc = "";
                        if (total == null) total = "";
                        if (fee == null) fee = "";
                        if (trn_desc == null) trn_desc = "";
                        if (times == null) times = "";


                        if (!section_name.equals("")) {
                            if (!prev_section_name.equals(section_name)) {
                                if (!prev_section_name.equals("")) {
                                    //TODO NOU
                                    //fc.write(str_to_bb(String.format("\t\t\t</SERVICE>\r\n"),Charset.defaultCharset()));//CPRD 3137 SERVICE TAG
                                    fc.write(str_to_bb(String.format("\t\t</SECTION>\r\n"), Charset.defaultCharset()));
                                }
                                fc.write(str_to_bb(String.format("\t\t<SECTION NAME=\"%s\">\r\n", section_name), Charset.defaultCharset()));
                                //prev_product_desc = "null";
                            }

                            //TODO NOU
                            //if (!prev_product_desc.equals(product_desc)) {
                            //    if (!prev_product_desc.equals("null")) {
                            //        fc.write(str_to_bb(String.format("\t\t\t</SERVICE>\r\n"),Charset.defaultCharset()));
                            //    }
                            fc.write(str_to_bb(String.format("\t\t\t<SERVICE>\r\n"), Charset.defaultCharset()));
                            fc.write(str_to_bb(String.format("\t\t\t\t<SERVICENAME>%s</SERVICENAME>\r\n", product_desc), Charset.defaultCharset()));
                            // }
                            fc.write(str_to_bb(String.format("\t\t\t\t<SERVICE1>\r\n"), Charset.defaultCharset()));
                            fc.write(str_to_bb(String.format("\t\t\t\t\t<SERVICE1NAME>%s</SERVICE1NAME>\r\n", trn_desc), Charset.defaultCharset()));
                            fc.write(str_to_bb(String.format("\t\t\t\t\t<fee>%s</fee>\r\n", fee), Charset.defaultCharset()));
                            fc.write(str_to_bb(String.format("\t\t\t\t\t<times>%s</times>\r\n", times), Charset.defaultCharset()));
                            fc.write(str_to_bb(String.format("\t\t\t\t\t<amount>%s %s</amount>\r\n", total, ccy), Charset.defaultCharset()));
                            fc.write(str_to_bb(String.format("\t\t\t\t</SERVICE1>\r\n"), Charset.defaultCharset()));
                            //TODO NOU
                            fc.write(str_to_bb(String.format("\t\t\t</SERVICE>\r\n"), Charset.defaultCharset())); /* NEW 9132021 */
                        }
                        prev_section_name = section_name;
                        //TODO NOU
                        //prev_product_desc = product_desc;

                    }//while (rs.next


                    if (are_statement) {

                        //pentru ultimul extras, pun partea de sfarsit
                        if (!section_name.equals("")) {
                            //TODO NOU
                            // fc.write(str_to_bb(String.format("\t\t\t</SERVICE>\r\n"),Charset.defaultCharset()));
                            fc.write(str_to_bb(String.format("\t\t</SECTION>\r\n"), Charset.defaultCharset()));
                        }
                        fc.write(str_to_bb(String.format("\t</sof>\r\n"), Charset.defaultCharset()));

                        fc.write(str_to_bb(String.format("\t<int_paid>\r\n"), Charset.defaultCharset()));

                    /*String sqlIntPaid = "select branch_code, " +
                            " account_number, " +
                            " product_description, " +
                            " ude_id, " +
                            " trim(to_char(ude_value,'99999999999999990.99')) as rate, " +
                            " trim(to_char(sum(total_stmt_interest),'99999999999999990.99')) suma " +
                            " from stg_fee_interests i inner join " + pschema_name + ".cstm_product t on prod=product_code " +//" + pschema_name + ".ictb_icalc_stmt_ee_cu
                            " where ude_id like 'DR%' " +
                            " and account_number=? " +
                            //" and i.to_dt between to_date(?,'dd-mm-yyyy') and to_date(?,'dd-mm-yyyy') "+ //value_date between ..
                            " group by branch_code, account_number,product_description,ude_id,ude_value " +
                            " order by ude_id";
							*/

					/*String sqlIntPaid = "select i.brn, " +
								   " i.acc, " +
									" t.product_description, " +
									" i.ude_id, " +
									" trim(to_char(i.ude_value,'99999999999999990.99')) as rate, " +
									" case when substr(i.result,1,1)='.' then '0' else '' end || SUBSTR(i.result,1,INSTR(i.result,'.'))|| SUBSTR(i.result,INSTR(i.result,'.')+1, 6)  as suma " +
									//" i.result " + // trim(to_char(result, '99999999999999990.99')) as suma //result este varchar
									" from ( select *  from ( " +
									" select row_number() over (partition by acc, value_date order by ude_value desc) rn,t.* " +
									" from " + pschema_name + ".ictb_icalc_stmt_ee_cu t " +
									" where UDE_ID like 'DR%' " +
									" )where rn=1 "+
									" )i " +
									" inner join " + pschema_name + ".cstm_product t on i.prod=t.product_code " +
								   " where i.acc=? " +
								   //" and from_dt >=to_date(?,'dd-mm-yyyy') and to_dt<=to_date(?,'dd-mm-yyyy') " +//modificat 09.09.2019
								    " and to_dt between to_date(?,'dd-mm-yyyy')-1 and to_date(?,'dd-mm-yyyy') " +
									" order by value_date";
					*/
                        //modificat 02.10.2019 -- pentru CUAT-1176


                        String sqlIntPaid = "select i.brn, " +
                                " i.acc, " +
                                " t.product_description, " +
                                //" i.ude_id, " +
                                " trim(rtrim(to_char(i.ude_value, 'FM999999999999990.9999999999'), '.')) as rate, " +
                                //" case when substr(i.result,1,1)='.' then '0' else '' end || SUBSTR(i.result,1,INSTR(i.result,'.'))|| SUBSTR(i.result,INSTR(i.result,'.')+1, 2)  as suma " +
                                " trim(to_char(i.suma_result,'99999999999999990.9999')) as suma " +
                                " from ( " +
                                //" 	select sum(round(to_number(case when substr(result,1,1)='.' then '0' else '' end || SUBSTR(result,1,INSTR(result,'.'))|| SUBSTR(result,INSTR(result,'.')+1, 10)),2)) as result " +
                                " 	select round(sum(to_number(case when substr(result,1,1)='.' then '0' else '' end || SUBSTR(result,1,INSTR(result,'.'))|| SUBSTR(result,INSTR(result,'.')+1, 10))),4) as suma_result " +
                                "   , acc, brn, prod, ude_value  " +
                                " 	from ( " +
                                " 		select row_number() over (partition by acc, value_date order by ude_value desc) rn,t.* " +
                                " 		from " + pschema_name + ".ictb_icalc_stmt_ee_cu t " +
                                " 		where UDE_ID like 'DR%' " +
                                " 		and t.brn = decode ((select count(DISTINCT BRN) from " + pschema_name + ".ictb_icalc_stmt_ee_cu " + //adaugat 30.06.2021 pentru CPRD-3190
                                "							where acc =t.acc AND PROD = T.PROD AND VALUE_DATE=T.VALUE_DATE  " + // modificat 21.07.2021 - CPRD-3190 --FROM_DT=T.FROM_DT AND TO_DT=T.TO_DT
                                "							group by acc,PROD,VALUE_DATE) " + // modificat 21.07.2021 - CPRD-3190 --FROM_DT,TO_DT) "+ //adaugat 30.06.2021 pentru CPRD-3190
                                "							,1,T.brn,'" + stmt_brn_code_prec + "' ) " + //adaugat 30.06.2021 pentru CPRD-3190
                                " 	)where rn=1 " +
                                " 	and to_dt between to_date(?,'dd-mm-yyyy') and to_date(?,'dd-mm-yyyy') " +
                                " 	group by acc,brn,prod ,ude_value" +
                                " )i " +
                                " inner join " + pschema_name + ".cstm_product t on i.prod=t.product_code " +
                                " where i.acc=? order by i.ude_value desc"; //am ordonat desc dupa ude_value sa afisez o singura data zero sau deloc

                        stmt2 = connection.prepareStatement(sqlIntPaid);
                        stmt2.setString(1, date_from);
                        stmt2.setString(2, date_to);
                        stmt2.setString(3, stmt_ac_no_prec);

                        rs2 = stmt2.executeQuery();
                        exista_tranzactie = false;
                        while (rs2.next()) {
                            String dr_int_rt = rs2.getString("rate");
                            String dr_int_amt = rs2.getString("suma");
                            String prod = rs2.getString("product_description");
                            prod = REPORT_UTILS.replaceCharacter(prod); //inlocuiesc caractere speciale

                            if (dr_int_rt == null) dr_int_rt = "0.00";
                            if (dr_int_amt == null) dr_int_amt = "0.0000";
                            if (prod == null) prod = "";
                            sume_zero = false;

                            if (!exista_tranzactie) {
                                //dr_int_amt = String.valueOf(Double.valueOf(dr_int_amt) + Double.valueOf(mgr_int_dr)); //la prima bucla adauga 0 sau cat este la primul extras
                                //CRPD 3190 Modificat 3/16/2021
                                //dr_int_amt = new BigDecimal(String.valueOf(Double.valueOf(dr_int_amt) + Double.valueOf(mgr_int_dr))).stripTrailingZeros().toPlainString();
                                BigDecimal bd = new BigDecimal(String.valueOf(Double.valueOf(dr_int_amt) + Double.valueOf(mgr_int_dr)));
                                bd = bd.setScale(4, BigDecimal.ROUND_UP); //maxim 4 zecimale
                                dr_int_amt = bd.stripTrailingZeros().toPlainString();
                            }
                            if (Double.parseDouble(dr_int_rt) == 0 && Double.parseDouble(dr_int_amt) == 0) {
                                sume_zero = true;
                            }
                            if (sume_zero == false || exista_tranzactie == false) { //scriu daca sumele sunt diferite de zero sau un singur zero
                                fc.write(str_to_bb(String.format("\t\t<service1 NAME=\"%s\">\r\n", prod), Charset.defaultCharset()));
                                fc.write(str_to_bb(String.format("\t\t\t<fee>%s%s</fee>\r\n", dr_int_rt, "%"), Charset.defaultCharset()));
                                fc.write(str_to_bb(String.format("\t\t\t<amount>DR %s %s</amount>\r\n", dr_int_amt, ccy), Charset.defaultCharset()));//modificat 29.04.2020 -->era: format_sold.format(Double.valueOf(dr_int_amt))
                                fc.write(str_to_bb(String.format("\t\t</service1>\r\n"), Charset.defaultCharset()));
                            }
                            exista_tranzactie = true;
                        }
                        rs2.close();
                        stmt2.close();

                        if (exista_tranzactie == false) { //daca nu am tranzactii, atunci verific daca am ceva pe col mea
                            //afisez daca gasesc ceva pe coloanele noi

                            if (Double.parseDouble(dr_interest_rt) != 0) { ///!dr_interest_rt.equals("0.00")
                                fc.write(str_to_bb(String.format("\t\t<service1 NAME=\"%s\">\r\n", dr_prod_desc), Charset.defaultCharset()));
                                fc.write(str_to_bb(String.format("\t\t\t<fee>%s%s</fee>\r\n", dr_interest_rt, "%"), Charset.defaultCharset()));
                                fc.write(str_to_bb(String.format("\t\t\t<amount>DR %s %s</amount>\r\n", mgr_int_dr, ccy), Charset.defaultCharset()));//la stmt_number=1 si mrg_int_dr<>0 atunci se va afisa, altfel va fi 0.
                                fc.write(str_to_bb(String.format("\t\t</service1>\r\n"), Charset.defaultCharset()));
                            } else if (Double.parseDouble(mgr_int_dr) != 0) { ///!mgr_int_dr.equals("0.0000")
                                fc.write(str_to_bb(String.format("\t\t<service1 NAME=\"%s\">\r\n", "Migration"), Charset.defaultCharset()));
                                fc.write(str_to_bb(String.format("\t\t\t<fee>%s%s</fee>\r\n", "0.00", "%"), Charset.defaultCharset()));
                                fc.write(str_to_bb(String.format("\t\t\t<amount>DR %s %s</amount>\r\n", mgr_int_dr, ccy), Charset.defaultCharset()));//la stmt_number=1 si mrg_int_dr<>0 atunci se va afisa, altfel va fi 0.
                                fc.write(str_to_bb(String.format("\t\t</service1>\r\n"), Charset.defaultCharset()));
                            }
                        }

                        fc.write(str_to_bb(String.format("\t</int_paid>\r\n"), Charset.defaultCharset()));


                        fc.write(str_to_bb(String.format("\t<int_earn>\r\n"), Charset.defaultCharset()));

                   /* String sqlIntEarn = "select branch_code, " +
                            " account_number, " +
                            " product_description, " +
                            " ude_id, " +
                            " trim(to_char(ude_value,'99999999999999990.99')) as rate, " +
                            " trim(to_char(sum(total_stmt_interest),'99999999999999990.99')) suma " +
                            " from stg_fee_interests i inner join " + pschema_name + ".cstm_product t on prod=product_code " +//" + pschema_name + ".ictb_icalc_stmt_ee_cu
                            " where ude_id like 'CR%' " +
                            " and account_number=? " +
                            //" and i.to_dt between to_date(?,'dd-mm-yyyy') and to_date(?,'dd-mm-yyyy') "+ //value_date between ...
                            " group by branch_code, account_number,product_description,ude_id,ude_value " +
                            " order by ude_id";

*/
                        //modificat 05.09.2019 --CUAT-406
					/*String sqlIntEarn = "select i.brn, " +
								   " i.acc, " +
									" t.product_description, " +
									" i.ude_id, " +
									" trim(to_char(i.ude_value,'99999999999999990.99')) as rate, " +
									" case when substr(i.result,1,1)='.' then '0' else '' end || SUBSTR(i.result,1,INSTR(i.result,'.'))|| SUBSTR(i.result,INSTR(i.result,'.')+1, 2)  as suma " +
									//" i.result " + // trim(to_char(result, '99999999999999990.99')) as suma //result este varchar
									" from ( select *  from ( " +
									" select row_number() over (partition by acc, value_date order by ude_value desc) rn,t.* " +
									" from " + pschema_name + ".ictb_icalc_stmt_ee_cu t " +
									" where UDE_ID like 'CR%' " +
									" )where rn=1 "+
									" )i " +
									" inner join " + pschema_name + ".cstm_product t on i.prod=t.product_code " +
								   " where i.acc=? " +
								   " and from_dt >=to_date(?,'dd-mm-yyyy') and to_dt<=to_date(?,'dd-mm-yyyy') " +
									" order by value_date";
									*/

                        String sqlIntEarn = "select i.brn, " + //modificat 21.12.2021 - CPRD-4910 - am adaugat pe group by si ude_value
                                " i.acc, " +
                                " t.product_description, " +
                                " i.ude_id, " +
                                " trim(rtrim(to_char(i.ude_value, 'FM999999999999990.9999999999'), '.')) as rate, " +
                                //" case when substr(i.suma,1,1)='.' then '0' else '' end || SUBSTR(i.suma,1,INSTR(i.suma,'.'))|| SUBSTR(i.suma,INSTR(i.suma,'.')+1, 2)  as suma  " +
                                " trim(to_char(i.suma_round,'99999999999999990.9999')) as suma " +
                                " from ( select * from ( " +
                                " select row_number() over (partition by acc,to_dt,ude_id,ude_value order by ude_value desc ) rn,round(t.suma,4) as suma_round ,t.* from ( " +
                                //" select sum(round(to_number(case when substr(result,1,1)='.' then '0' else '' end || SUBSTR(result,1,INSTR(result,'.'))|| SUBSTR(result,INSTR(result,'.')+1, 10)),2)) " +
                                " select sum(to_number(case when substr(result,1,1)='.' then '0' else '' end || SUBSTR(result,1,INSTR(result,'.'))|| SUBSTR(result,INSTR(result,'.')+1, 10))) " +
                                " over (partition by acc,to_dt,ude_id,ude_value order by to_dt) as suma,t.* " +
                                " from  " + pschema_name + ".ictb_icalc_stmt_ee_cu t " +
                                " where  ude_id like 'CR%' " +
                                " 		and t.brn = decode ((select count(DISTINCT BRN) from " + pschema_name + ".ictb_icalc_stmt_ee_cu " + //adaugat 30.06.2021 pentru CPRD-3190
                                "							where acc =t.acc AND PROD = T.PROD AND VALUE_DATE=T.VALUE_DATE " + //modificat 21.07.2021 - CPRD-3190 --FROM_DT=T.FROM_DT AND TO_DT=T.TO_DT
                                "							group by acc,PROD,VALUE_DATE) " + // modificat 21.07.2021 - CPRD-3190 --FROM_DT,TO_DT) "+ //adaugat 30.06.2021 pentru CPRD-3190
                                "							,1,T.brn,'" + stmt_brn_code_prec + "' ) " + //adaugat 30.06.2021 pentru CPRD-3190
                                " )t  ) where rn=1 " +
                                " )i " +
                                " inner join " + pschema_name + ".cstm_product t on i.prod=t.product_code " +
                                " where i.acc=? " +
                                //" and from_dt >=to_date(?,'dd-mm-yyyy') and to_dt<=to_date(?,'dd-mm-yyyy') " +//modificat 09.09.2019
                                " and to_dt between to_date(?,'dd-mm-yyyy') and to_date(?,'dd-mm-yyyy') " +
                                " order by i.ude_value desc, value_date"; //modificat 21.12.2021 am ordonat desc dupa ude_value sa afisez o singura data zero sau deloc

                        stmt2 = connection.prepareStatement(sqlIntEarn);
                        stmt2.setString(1, account_number);
                        stmt2.setString(2, date_from);
                        stmt2.setString(3, date_to);

                        rs2 = stmt2.executeQuery();
                        exista_tranzactie = false;
                        while (rs2.next()) {
                            String cr_int_rt = rs2.getString("rate");
                            String cr_int_amt = rs2.getString("suma");
                            String prod = rs2.getString("product_description");
                            prod = REPORT_UTILS.replaceCharacter(prod); //inlocuiesc caractere speciale

                            if (cr_int_rt == null) cr_int_rt = "0.00";
                            if (cr_int_amt == null) cr_int_amt = "0.0000";
                            if (prod == null) prod = "";
                            sume_zero = false;

                            if (!exista_tranzactie) {
                                //cr_int_amt = String.valueOf(Double.valueOf(cr_int_amt) + Double.valueOf(mgr_int_cr)); //la prima bucla adauga 0 sau cat este la primul extras
                                //CRPD 3190 Modificat 3/16/2021
                                BigDecimal bd = new BigDecimal(String.valueOf(Double.valueOf(cr_int_amt) + Double.valueOf(mgr_int_cr)));
                                bd = bd.setScale(4, BigDecimal.ROUND_UP);
                                cr_int_amt = bd.stripTrailingZeros().toPlainString();
                            }
                            if (Double.parseDouble(cr_int_rt) == 0 && Double.parseDouble(cr_int_amt) == 0) {
                                sume_zero = true;
                            }
                            if (sume_zero == false || exista_tranzactie == false) { //scriu daca sumele sunt diferite de zero sau un singur zero
                                fc.write(str_to_bb(String.format("\t\t<service1 NAME=\"%s\">\r\n", prod), Charset.defaultCharset()));
                                fc.write(str_to_bb(String.format("\t\t\t<fee>%s%s</fee>\r\n", cr_int_rt, "%"), Charset.defaultCharset()));
                                fc.write(str_to_bb(String.format("\t\t\t<amount>CR %s %s</amount>\r\n", cr_int_amt, ccy), Charset.defaultCharset()));// modificat 29.04.2020 --era: format_sold.format(Double.valueOf(cr_int_amt))
                                fc.write(str_to_bb(String.format("\t\t</service1>\r\n"), Charset.defaultCharset()));
                            }
                            exista_tranzactie = true;
                        }
                        rs2.close();
                        stmt2.close();

                        if (exista_tranzactie == false) { //daca nu am tranzactii, atunci verific daca am ceva pe col mea
                            //afisez daca gasesc ceva pe coloanele noi
                            if (Double.parseDouble(cr_interest_rt_t1) != 0) { //!cr_interest_rt_t1.equals("0.00")
                                fc.write(str_to_bb(String.format("\t\t<service1 NAME=\"%s\">\r\n", cr_prod_desc), Charset.defaultCharset()));
                                fc.write(str_to_bb(String.format("\t\t\t<fee>%s%s</fee>\r\n", cr_interest_rt_t1, "%"), Charset.defaultCharset()));
                                fc.write(str_to_bb(String.format("\t\t\t<amount>CR %s %s</amount>\r\n", mgr_int_cr, ccy), Charset.defaultCharset()));
                                fc.write(str_to_bb(String.format("\t\t</service1>\r\n"), Charset.defaultCharset()));
                            } else if (Double.parseDouble(mgr_int_cr) != 0) { //!mgr_int_cr.equals("0.0000")
                                fc.write(str_to_bb(String.format("\t\t<service1 NAME=\"%s\">\r\n", "Migration"), Charset.defaultCharset()));
                                fc.write(str_to_bb(String.format("\t\t\t<fee>%s%s</fee>\r\n", "0.00", "%"), Charset.defaultCharset()));
                                fc.write(str_to_bb(String.format("\t\t\t<amount>CR %s %s</amount>\r\n", mgr_int_cr, ccy), Charset.defaultCharset())); //pe T1 afisez dobanda acumulata daca sunt pe primul extras si are dobanda inainte de migrare, altfel e 0
                                fc.write(str_to_bb(String.format("\t\t</service1>\r\n"), Charset.defaultCharset()));
                            }


                            if (Double.parseDouble(cr_interest_rt_t2) != 0) { //!cr_interest_rt_t2.equals("0.00")
                                fc.write(str_to_bb(String.format("\t\t<service1 NAME=\"%s\">\r\n", cr_prod_desc), Charset.defaultCharset()));
                                fc.write(str_to_bb(String.format("\t\t\t<fee>%s%s</fee>\r\n", cr_interest_rt_t2, "%"), Charset.defaultCharset()));
                                fc.write(str_to_bb(String.format("\t\t\t<amount>CR 0.00 %s</amount>\r\n", ccy), Charset.defaultCharset()));
                                fc.write(str_to_bb(String.format("\t\t</service1>\r\n"), Charset.defaultCharset()));
                            }
                            if (Double.parseDouble(cr_interest_rt_t3) != 0) { //!cr_interest_rt_t3.equals("0.00")
                                fc.write(str_to_bb(String.format("\t\t<service1 NAME=\"%s\">\r\n", cr_prod_desc), Charset.defaultCharset()));
                                fc.write(str_to_bb(String.format("\t\t\t<fee>%s%s</fee>\r\n", cr_interest_rt_t3, "%"), Charset.defaultCharset()));
                                fc.write(str_to_bb(String.format("\t\t\t<amount>CR 0.00 %s</amount>\r\n", ccy), Charset.defaultCharset()));
                                fc.write(str_to_bb(String.format("\t\t</service1>\r\n"), Charset.defaultCharset()));
                            }
                            if (Double.parseDouble(cr_interest_rt_t4) != 0) { //!cr_interest_rt_t4.equals("0.00")
                                fc.write(str_to_bb(String.format("\t\t<service1 NAME=\"%s\">\r\n", cr_prod_desc), Charset.defaultCharset()));
                                fc.write(str_to_bb(String.format("\t\t\t<fee>%s%s</fee>\r\n", cr_interest_rt_t4, "%"), Charset.defaultCharset()));
                                fc.write(str_to_bb(String.format("\t\t\t<amount>CR 0.00 %s</amount>\r\n", ccy), Charset.defaultCharset()));
                                fc.write(str_to_bb(String.format("\t\t</service1>\r\n"), Charset.defaultCharset()));
                            }
                        }

                        fc.write(str_to_bb(String.format("\t</int_earn>\r\n"), Charset.defaultCharset()));

                        fc.write(str_to_bb(String.format("\t<add_info>\r\n"), Charset.defaultCharset()));
                        fc.write(str_to_bb(String.format("\t\t<add_information>Additional information</add_information>\r\n"), Charset.defaultCharset()));
                        fc.write(str_to_bb(String.format("\t\t<add_information2>Additional info</add_information2>\r\n"), Charset.defaultCharset()));
                        fc.write(str_to_bb(String.format("\t</add_info>\r\n"), Charset.defaultCharset()));


                        fc.write(str_to_bb(String.format("</doc>\r\n"), Charset.defaultCharset()));
                        if (isEOY == false) {
                            fc.write(str_to_bb(String.format("</Statements>\r\n"), Charset.defaultCharset()));//CHG
                        }


                        if (!isEOY) {
                            try (PreparedStatement updStmt = connection.prepareStatement("update bv_fees_statements a set a.status=3 where status=2 and fees_id=?")) {
                                updStmt.setLong(1, fees_id);
                                updStmt.executeUpdate();
                            }
                            connection.commit();
                        } else {
                            try (PreparedStatement updStmt = connection.prepareStatement("update bv_fees_statements a set a.status=3 where status=1")) {
                                updStmt.executeUpdate();
                            }
                            connection.commit();
                            //TODO #### INCHIDE ROOT LAST STAMENT EOY
                            fc.write(str_to_bb(String.format("</Statements>\r\n"), Charset.defaultCharset()));//schimbat 1/12/2021
                        }

                        nrStatements++;
                        completedFeeFiles++;
                        if (!(fl == null)) {
                            fl.release();//unlock file
                        }
                        if (!(raf == null)) {
                            raf.close();
                        }
                        if (!(fc == null)) {
                            fc.close();
                        }
                        if (outputFile != null) {
                            String reportedName = (!ptip.equals("adhoc") && !isEOY)
                                    ? (STMT_DEL_METHOD + "/" + outputFile.getName())
                                    : outputFile.getName();
                            ProgressReporter.generationFileDone(reportedName, filePath, account_number, -1,
                                    outputFile.exists() ? outputFile.length() : -1L, completedFeeFiles, totalFeeStatements);
                        }
                    }
                    ProgressReporter.generationPhaseDone(completedFeeFiles, totalFeeStatements);

                    //todo end of parcurs toate statements

                    //fac statusul P pe tabela lor:
                    if (ptip.equals("adhoc") && are_statement) {
                        PreparedStatement pstm = connection.prepareStatement("Update " + pschema_name + ".sttm_cust_sof_custom t set t.status='P' where cust_ac_no=? and t.status = 'W' AND t.auth_stat ='A' and t.record_stat = 'O' and t.print_mode='I'");
                        pstm.setString(1, pr.getContadhoc());
                        pstm.executeUpdate();
                        pstm.close();
                    } else {
                        if (ptip.equals("adhoc")) {//setez E, pentru ca nu s-a generat extrasul (posibil nu are account_class din lista relevant account class)
                            PreparedStatement pstm = connection.prepareStatement("Update " + pschema_name + ".sttm_cust_sof_custom t set t.status='E' where cust_ac_no=? and t.status = 'W' AND t.auth_stat ='A' and t.record_stat = 'O' and t.print_mode='I'");
                            pstm.setString(1, pr.getContadhoc());
                            pstm.executeUpdate();
                            pstm.close();
                            throw new Exception(" Account number " + pr.getContadhoc() + " not in bv_fees_statements table! ");
                        }
                    }
                    REPORT_UTILS.updateProcessStatus(pr.getId(), 10, 0, null, connection);//todo update process status, fara eroare
                }//End of DACA PR_STATUS este 3
            } catch (Exception e) {
                if (connection != null) {
                    String errMsg = e.getMessage();//sa ia si linia
                    REPORT_UTILS.updateProcessStatus(pr.getId(), 10, 1, errMsg, connection);
                    //REPORT_UTILS.cleanup(connection, stmt, rs, pstmt);
                }
                datacurenta = REPORT_UTILS.formatdata();
                pwLog.write("Error: Generating fee files!" + " " + datacurenta + newLine);
                pwLog.write(REPORT_UTILS.getCustomStackTrace(e));
                pwLog.flush();
                //pwLog.close();
            }
            /*finally {
                try {
                    if(rs != null) rs.close();
                    if(rs2 != null)  rs2.close();
                    if(rs3 != null)  rs3.close();
                    if(rs4 != null)  rs4.close();
                    if(stmt != null)  stmt.close();
                    if(stmt2 != null) stmt2.close();
                    if(stmt3 != null)  stmt3.close();
                    if(stmt4 != null)  stmt4.close();
                    if(pstmt != null)  pstmt.close();
                    if(connection!=null) connection.close();
                }
                catch (SQLException e){
                    e.printStackTrace();
                }
            }*/
        }
        REPORT_UTILS.cleanup(connection, stmt, rs, pstmt);//curata resurse
        pwLog.write("Done! " + REPORT_UTILS.formatdata() + newLine);
        pwLog.flush();

        if (ptip.equals("batch") && !isEOY) { /////modificat 11.10.2021 -> nu mai apelez pentru EOY
            System.out.println("CALLING PACKAGE FILES!!");
            REPORT_UTILS.packageFiles("SOFF", filePath, "BATCH");
        }
        pwLog.write("Done! " + REPORT_UTILS.formatdata() + newLine);
        pwLog.flush();
        pwLog.close();
        System.out.println("Done!");
        try {
            if (rs != null) rs.close();
            if (rs2 != null) rs2.close();
            if (rs3 != null) rs3.close();
            if (rs4 != null) rs4.close();
            if (stmt != null) stmt.close();
            if (stmt2 != null) stmt2.close();
            if (stmt3 != null) stmt3.close();
            if (stmt4 != null) stmt4.close();
            if (pstmt != null) pstmt.close();
            if (connection != null) connection.close();
        } catch (SQLException e) {
            e.printStackTrace();
        }

    }

    public static Process insertAdhocProcess(Connection conn, String account_number) throws Exception {
        String bank_date = "";
        Process p = new Process();

        bank_date = REPORT_UTILS.getPrevBankDate(conn, REPORT_UTILS.getSchemaName(conn));

        PreparedStatement pstmt = null;
        ResultSet rs = null;
        long id = 0;

        pstmt = conn.prepareStatement("SELECT bv_processes_sq.nextval FROM DUAL");
        rs = pstmt.executeQuery();
        if (rs.next()) {
            id = rs.getLong(1);
            pstmt.close();
            rs.close();
        }

        String sqlInsert = "insert into bv_processes(pr_id, \n" +
                "pr_type, \n" +
                "pr_status, \n" +
                "pr_errors, \n" +
                "pr_bank_date, \n" +
                "pr_started, \n" +
                "pr_date_created, \n" +
                "pr_created_by, \n" +
                "pr_cont_adhoc, \n" +
                "pr_reason, \n" +
                "pr_run_type) values (?,10,1,0,to_date(?,'yyyymmdd'),sysdate,sysdate,'admin',?,'adhoc','adhoc') ";
        pstmt = conn.prepareStatement(sqlInsert);
        pstmt.setLong(1, id);
        pstmt.setString(2, bank_date);
        pstmt.setString(3, account_number);
        //System.out.println("acc="+account_number+" bank="+bank_date+" id="+id+" sql="+sqlInsert);
        pstmt.executeUpdate();
        conn.commit();
        pstmt.close();
        p.setId(id);
        p.setContadhoc(account_number);
        p.setBankDate(bank_date);
        p.setStatus("1");
        return p;
    }

    public static ByteBuffer str_to_bb(String msg, Charset charset) {
        return ByteBuffer.wrap(msg.getBytes(charset));
    }

}