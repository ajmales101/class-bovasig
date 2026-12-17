package CSVREPORTS;

import UTILS.Process;
import UTILS.ProgressReporter;
import UTILS.REPORT_UTILS;
import oracle.jdbc.OracleCallableStatement;
import oracle.jdbc.OracleTypes;
import oracle.sql.NUMBER;

import java.io.*;
import java.math.BigDecimal;
import java.nio.ByteBuffer;
import java.nio.channels.FileChannel;
import java.nio.channels.FileLock;
import java.nio.charset.Charset;
import java.sql.*;
import java.text.DateFormat;
import java.text.NumberFormat;
import java.text.SimpleDateFormat;
import java.util.ArrayList;
import java.util.Locale;
import java.util.Properties;



public class FEE_REPORTS_EOY {
  public static final String sPathDev = "select pr_valoare2_EN from bv_parametrii where pr_nume='XML_SOF' and pr_valoare1_en='dev'";
  public static final String sPathUat = "select pr_valoare2_EN from bv_parametrii where pr_nume='XML_SOF' and pr_valoare1_en='uat'";
  public static final String sPathProd = "select pr_valoare2_EN from bv_parametrii where pr_nume='XML_SOF' and pr_valoare1_en='prod'";
  private static final String sqlBank = "select pr_valoare1_en from bv_parametrii where pr_nume='BANK_ADDRESS' order by pr_id";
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
          " FROM BV_FEES_STATEMENTS_EOY a " +
          " left join (" +
          " select ac_no, product_description, trn_desc,trn_code,unit_fee,fee_heading, drcr_ind, count(*) as cate,sum(amount) as amount" +
          " from stg_fees_transactions_eoy " +
          " group by ac_no, product_description, trn_desc,trn_code,unit_fee,fee_heading, drcr_ind) t " +
          " on (a.account_number=t.ac_no) " +
          " WHERE a.status=1" +
          //" ORDER BY a.branch_code, a.account_number, t.fee_heading, t.product_description, t.trn_desc";
          " ) ORDER BY lf, branch_code, account_number, fee_heading, product_description, trn_desc";
  private static final int pr_type = 20;
  private static String newLine = "\r\n";

  public static void main(String[] args) {

    //todo Scrierea la EOY difera trebuie 2000 extrase per fisier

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
    long processId = -1;//poate sa ii dea id-ul de proces sau nu
    ArrayList<Process> procese = new ArrayList<>();//procesul de rulat sau procesele(La adhoc)

    //File lock
    RandomAccessFile raf = null;
    FileChannel fc = null;
    FileLock fl = null;


    if (args.length >= 1) {
      runType = args[0].toUpperCase();

      if (runType.equals("DEV") || runType.equals("GSIT") || runType.equals("TEST")) {
        if (runType.equals("DEV")) {
          pnumelog = "/export/home/oracle/bovasig_home/SOF/LOGS/" + "FEES_DEV_EOY_" + REPORT_UTILS.currentDateLogName() + ".log";
        } else if (runType.equals("GSIT")) {
          pnumelog = "/u01/file_exchange/bovasig/XmlOutput/LOGS/" + "FEES_GSIT_EOY_" + REPORT_UTILS.currentDateLogName() + ".log";
        } else if (runType.equals("TEST")) {
          pnumelog = "/u01/file_exchange/bovasig/XmlOutput/LOGS/" + "FEES_TEST_EOY_" + REPORT_UTILS.currentDateLogName() + ".log";
        }
      } else {
        System.out.println("Invalid argument: " + runType + ". Expected values: DEV, GSIT OR TEST.");
        return;
      }
    } else {
      System.out.println("NOT ENOUGH INPUT ARGUMENTS");
      return;
    }


    if (args.length >= 2) {//optional id (ramane -1 , sau ce e dat )
      if (args[1] != null) {
        try {
          processId = Long.parseLong(args[1]);
          System.out.println("STARTED RUNNING FEE PROCESS:" + processId);//daca nu il da, rulat manual => pun functii de luat aici

        } catch (Exception e) {
          System.out.println("NO PROCESS ID GIVEN TO FEE_REPORTS_EOY");
        }
      }
    } else {
      System.out.println("NO PROCESS ID GIVEN TO FEE_REPORTS_EOY");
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
      REPORT_UTILS.cleanup(connection, stmt, rs, pstmt);
      return;
    }

      pwLog.write(line); //daca am ajuns aici, sunt pe batch  --> scriu in log
      pwLog.flush();
      //todo LA UN MOMENT DAT POATE FI DOAR UN PROCES CU STATUS 3 IN TABEL
      try {
        Process eoyProc = REPORT_UTILS.getProcessToRun(connection, pr_type, processId);
        if (eoyProc == null) {
          throw new Exception("There are no processes to run right now");
        }
        procese.add(eoyProc);
        //todo DACA ESTE PROCES BATCH CU REASION EOY
        System.out.println("Procesul=" + procese.get(0).toString());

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
      filePath = filePath + datacurentaAnLunaZi + "_"+ procese.get(0).getId() + "_EOY" +(Integer.valueOf(procese.get(0).getBankDate().substring(0, 4)) - 1);//REPORT_UTILS.getPrevYear(connection, processId);
      REPORT_UTILS.create_folder(filePath);//creez folderul pentru EOY
    //todo FISIERUL IN CARE SCRIE ( SE RECREAZA PT FIECARE STATEMENT SAU SCRIE CU APPEND)
    File outputFile = null;
    for (Process pr : procese) {

      try {
        if (pr.getStatus().equals("1")) {
          String querry = "begin ? := fee_statements_pkg_eoy.accounts_set(?); end;";//face status 3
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
          int totalFeeEoy = -1;
          try (Statement countStmt = connection.createStatement();
               ResultSet countRs = countStmt.executeQuery("select count(*) from (" + sqlStmt + ")")) {
            if (countRs.next()) {
              totalFeeEoy = countRs.getInt(1);
            }
          } catch (SQLException ignored) {
            totalFeeEoy = -1;
          }
          int completedFeeEoy = 0;
          ProgressReporter.generationPhaseStart(totalFeeEoy, filePath);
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

                String sqlIntPaid = "select rate, suma, product_description from sof_int_all_dr where acc=?";

                stmt2 = connection.prepareStatement(sqlIntPaid);

                stmt2.setString(1, stmt_ac_no_prec);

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

                String sqlIntEarn = new StringBuilder().append("select rate, suma, product_description from sof_int_all_cr").append(" where acc = ?").toString();



                stmt2 = connection.prepareStatement(sqlIntEarn);
                stmt2.setString(1, stmt_ac_no_prec);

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

                fc.write(str_to_bb(String.format("</Statements>\r\n"), Charset.defaultCharset()));//CHG

                nrStatements++;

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


              //scrie detaliile de inceput pt statement
              //outputFile = new File(filePath, "SOFF_" + local_foreign + "_" + REPORT_UTILS.currentDateFileName() + "_" + REPORT_UTILS.currentDateLogName() + ".xml");
              outputFile = new File(filePath, file_name.replace("batch", local_foreign));//todo creaza new file (un fisier per cont) - VLAD 14.11.2024
              ProgressReporter.generationFileStart(outputFile.getName(), filePath, account_number, completedFeeEoy, totalFeeEoy);
              raf = new RandomAccessFile(outputFile, "rw");
              fc = raf.getChannel();
              fl = fc.tryLock();


              fc.write(str_to_bb(String.format("<?xml version=\"1.0\" encoding=\"UTF-8\" standalone=\"yes\"?>\r\n"), Charset.defaultCharset()));
              fc.write(str_to_bb(String.format("<Statements>\r\n"), Charset.defaultCharset()));//schimbat 1/12/2021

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


            String sqlIntPaid = "select rate, suma, product_description from sof_int_all_dr where acc=?";

            stmt2 = connection.prepareStatement(sqlIntPaid);
            stmt2.setString(1, stmt_ac_no_prec);

            pwLog.write("Se apeleaza query:  " + stmt2.toString() + " " + REPORT_UTILS.formatdata() + newLine);
            pwLog.flush();
            //pwLog.close();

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
            String sqlIntEarn = new StringBuilder().append("select rate, suma, product_description from sof_int_all_cr ").append("where acc = ?").toString();

            stmt2 = connection.prepareStatement(sqlIntEarn);
            stmt2.setString(1, account_number);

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

            fc.write(str_to_bb(String.format("</Statements>\r\n"), Charset.defaultCharset()));//CHG


            String cmdUpdate2 = "update BV_FEES_STATEMENTS_EOY a set a.status=3 where status=1";
            stmt2 = connection.prepareStatement(cmdUpdate2);
            stmt2.executeUpdate();
            connection.commit();
            stmt2.close();

            nrStatements++;
            completedFeeEoy++;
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
              ProgressReporter.generationFileDone(outputFile.getName(), filePath, account_number, -1,
                  outputFile.exists() ? outputFile.length() : -1L, completedFeeEoy, totalFeeEoy);
            }
          }
          ProgressReporter.generationPhaseDone(completedFeeEoy, totalFeeEoy);

          //todo end of parcurs toate statements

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
    }
    REPORT_UTILS.cleanup(connection, stmt, rs, pstmt);//curata resurse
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

  public static ByteBuffer str_to_bb(String msg, Charset charset) {
    return ByteBuffer.wrap(msg.getBytes(charset));
  }

}