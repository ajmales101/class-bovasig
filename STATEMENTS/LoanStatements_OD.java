package STATEMENTS;

import UTILS.Process;
import UTILS.REPORT_UTILS;
import com.sun.org.apache.xerces.internal.parsers.DOMParser;
import oracle.jdbc.OracleCallableStatement;
import oracle.jdbc.OracleTypes;

import java.io.File;
import java.io.FileWriter;
import java.io.IOException;
import java.io.PrintWriter;
import java.nio.file.FileAlreadyExistsException;
import java.sql.*;
import java.text.DateFormat;
import java.text.NumberFormat;
import java.text.ParseException;
import java.text.SimpleDateFormat;
import java.util.*;
import java.util.Date;


public class LoanStatements_OD {

    public static final String sPathDev = "select pr_valoare2_EN from bv_parametrii where pr_nume='LOAN_OUTPUT_DIR' and pr_valoare1_en='dev'";
    public static final String sPathUat = "select pr_valoare2_EN from bv_parametrii where pr_nume='LOAN_OUTPUT_DIR' and pr_valoare1_en='uat'";
    public static final String sPathProd = "select pr_valoare2_EN from bv_parametrii where pr_nume='LOAN_OUTPUT_DIR' and pr_valoare1_en='prod'";

    public  static final String adhoc_PathDev = "select pr_valoare2_EN from bv_parametrii where pr_nume='ADHOC_STATEMENTS_PATH' and pr_valoare1_en='dev'";
    public  static final String adhoc_PathUat = "select pr_valoare2_EN from bv_parametrii where pr_nume='ADHOC_STATEMENTS_PATH' and pr_valoare1_en='uat'";
    public  static final String adhoc_PathProd = "select pr_valoare2_EN from bv_parametrii where pr_nume='ADHOC_STATEMENTS_PATH' and pr_valoare1_en='prod'";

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
            " ,account_status"+
            " from BV_LOAN_STMT_OD "+
            " where lnst_status=1 ";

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
            " rnog_trn_component_type "+
            " from stg_loan_trn_od "+
            " where account_number=? "+
            " order by event_seq_no,rnog_trn_component_type";

    public static String updateStatement="update BV_LOAN_STMT_OD a set a.lnst_status=? where lnst_id=?"; /// #####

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
            " amount_tag ,event_entry_sr_no " +
            " from stg_cltb_trn_od " +
            " where account_number=?  " +
            " and event_code=?  " +
            " and value_date= to_date(?,'dd.mm.yyyy') " +
            " and event_seq_no=to_number(?) " +
            " and rnog_trn_component_type=?"+
            " ) where rn=1 " +
            " order by event_entry_sr_no";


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
        //PreparedStatement pstmtUpdateAdhoc=null;
        OracleCallableStatement opstmt=null;

        String schemaName="";

        Process p=null;//todo procesul care ruleaza(ASTA LA BATCH)
        String enviroment="";//TEST SAU GSIT
        long processId=-1;//todo poate sa ii dea id proces pentru care s-a rulat pachetul
        long idProcessAdhoc=-1;//pt update id process adhoc (cand da crash)

        //log and other
        //String run_type=null;
        String datacurenta= REPORT_UTILS.formatdata();
        String xml_output="/export/home/oracle/bovasig_home/RegeneratedLoanStmtOD_" + REPORT_UTILS.currentDateLogName() ; ///#####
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

        pnumelog="/export/home/oracle/bovasig_home/"+"XmlLoanOD_"+ REPORT_UTILS.currentDateLogName()+".log"; // #####

        if(args.length>=1){// 2 #####
            enviroment=args[0];//todo GSIT SAU TEST
            if(!enviroment.equals("GSIT") && !enviroment.equals("TEST") && !enviroment.equals("DEV")){
                System.out.println("Enviroment must be GSIT OR TEST or DEV");
                return;
            }
        }
        else{
            System.out.println("NOT ENOUGHT INPUT ARGUMENTS");
            return;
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
        pwLog.write("Info: File_Path: " +xml_output+ " " + datacurenta + newLine);
        pwLog.flush();

        if(!new File(xml_output).exists()) //creez folder
        {
            new File(xml_output).mkdirs();
        }
        if(!new File(xml_output).exists())
        {
            //nu a putut sa faca fisierul
            datacurenta= REPORT_UTILS.formatdata();
            line="Error: Couldn't create "+xml_output +" folder. "+datacurenta+newLine;
            pwLog.write(line);
            pwLog.flush();
            pwLog.close();
            return;
        }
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

        try {
            stmt=connection.prepareStatement(sqlLoanStmt); //// am comentat asta ////+(run_type.equals("adhoc") ? " and nvl(adhoc_flag,'N')='Y'" : " and nvl(adhoc_flag,'N')<>'Y'")); ########
            rs =stmt.executeQuery(sqlLoanStmt); // am comentat asta ////// +(run_type.equals("adhoc") ? " and nvl(adhoc_flag,'N')='Y'" : " and nvl(adhoc_flag,'N')<>'Y'"));   ########
            pstmt=connection.prepareStatement(sqlTrn);
            pstm2=connection.prepareStatement(updateStatement);
            pstm3=connection.prepareStatement(sqlTrn2);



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


                pstm2.setInt(1,2);//UPDATE PE STATEMENT
                pstm2.setLong(2,stmt_id);
                pstm2.addBatch();

                //*/
                File outputFile = new File(xml_output +"/"+ OUTPUTFILE);//todo creaza new file (un fisier per cont)
                FileWriter fw = new FileWriter(outputFile);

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
                pstmt.setString(1,ACCOUNT_NUMBER);//todo prepared statement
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

                    pstm3.setString(1,ACCOUNT_NUMBER);
                    //pstm3.setString(2,branch_code); // --modificat 07.02.2020
                    pstm3.setString(2,trn_event_code);
                    pstm3.setString(3,value_date); //trn_date);
                    pstm3.setString(4,event_seq_no);
                    pstm3.setString(5,rnog_trn_component_type); //adaugat 08.04.2020 pentru CPRD-1314
                    rs2 = pstm3.executeQuery();
                    while(rs2.next()){
                        amount=rs2.getString("trn_amount");
                        component_desc=rs2.getString("component_desc");


                        if(amount==null)amount="";
                        if(component_desc==null)component_desc="";


                        fw.write(String.format("\t\t\t\t<%s>%s</%s>\r\n",component_desc,format_sold.format(Double.valueOf(amount)),component_desc));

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
                fw.close();


                pstm2.setInt(1,3);
                pstm2.setLong(2,stmt_id);
                pstm2.addBatch();

                if (j % 1000 == 0 ) {
                    pstm2.executeBatch(); // Execute every 1000 items.
                    connection.commit();
                }


                datacurenta = REPORT_UTILS.formatdata();
                line = "Info: XML file generation finished: " + OUTPUTFILE + " Tranzactions:" + NrTranzactii + " " + datacurenta + newLine;
                pwLog.write(line);
                pwLog.flush();

                idProcessAdhoc=-1;

            }//todo end of big while
            pstm2.executeBatch();//executa ce a mai ramas in batch
            connection.commit();
            rs.close();
            stmt.close();
            pstmt.close();
            pstm3.close();
            pstm2.close();


            datacurenta= REPORT_UTILS.formatdata();
            line="Info: Done "+datacurenta+newLine;
            pwLog.write(line);
            pwLog.flush();
            pwLog.close();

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
            try {
                if (rs != null) rs.close();
                if (rs1 != null) rs1.close();
                if (rs2 != null) rs2.close();
                if (stmt != null) stmt.close();
                if (stmt1 != null) stmt1.close();
                if (stmt2 != null) stmt2.close();
                if(pstmt!=null)pstmt.close();
                if(pstm2!=null)pstm2.close();
                if(pstm3!=null)pstm3.close();
                if (opstmt != null) opstmt.close();
                if (connection != null) connection.close();
            } catch (SQLException e) {
                e.printStackTrace();
            }
        }
    }//main
}
