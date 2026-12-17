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


public class COR90_FORWARD_CUST{


    public static final String malt = "select id_rptg_subm_ent1 from STG_FW_CUST where rownum=1";

    //public static final String getid = "select NewFW_Cust_sq.nextval from dual";
    public static final String sPathDev = "select pr_valoare2_EN from bv_parametrii where pr_nume='OUTPUT_DIR_FW' and pr_valoare1_en='dev'";
    public static final String sPathUat = "select pr_valoare2_EN from bv_parametrii where pr_nume='OUTPUT_DIR_FW' and pr_valoare1_en='uat'";
    public static final String sPathProd = "select pr_valoare2_EN from bv_parametrii where pr_nume='OUTPUT_DIR_FW' and pr_valoare1_en='prod'";

    public static final String SELECT_QUERY = "SELECT message_ref, \r\n" +
            "tr_typ, \r\n" +
            "trim(to_char(sequence_no, '999999999999999')) sequence_no, \r\n" +
            "id_type_rptg_cpty1, \r\n" +
            "id_rptg_cpty1, \r\n" +
            "rptg_cpty_ctr1, \r\n" +
            "corporate_sector_id1, \r\n" +
            "nature_rptg_cpty1, \r\n" +
            "id_type_other_cpty1, \r\n" +
            "id_other_cpty1, \r\n" +
            "other_cpty_ctr1, \r\n" +
            "broker_id_type1, \r\n" +
            "broker_id1, \r\n" +
            "id_type_rpt_subm_ent1, \r\n" +
            "id_rptg_subm_ent1, \r\n" +
            "clearing_member_id_type1, \r\n" +
            "clearing_member_id1, \r\n" +
            "beneficiary_id_type1, \r\n" +
            "beneficiary_id1, \r\n" +
            "trading_capacity_id1, \r\n" +
            "counterparty_side_id1, \r\n" +
            "commercial_activity_id1, \r\n" +
            "clearing_threshold_id1, \r\n" +
            "trim(to_char(contract_value_id1, '999999999999999.99')) contract_value_id1, \r\n" +
            "ccy_value_id1, \r\n" +
            "valuation_timestamp_id1, \r\n" +
            "valuation_type_id1, \r\n" +
            "collateralisation_id1, \r\n" +
            "collateral_portfolio_id1, \r\n" +
            "collateral_portfolio_code_id1, \r\n" +
            "collateral_date_id1, \r\n" +
            "initial_margin_post_id1, \r\n" +
            "ccy_initial_margin_post_id1, \r\n" +
            "variation_margin_post_id1, \r\n" +
            "ccy_variation_margin_post_id1, \r\n" +
            "initial_margin_rec_id1, \r\n" +
            "ccy_initial_margin_rec_id1, \r\n" +
            "variation_margin_rec_id1, \r\n" +
            "ccy_variation_margin_rec_id1, \r\n" +
            "excess_collateral_post_id1, \r\n" +
            "ccy_excess_collateral_post_id1, \r\n" +
            "excess_collateral_rec_id1, \r\n" +
            "ccy_excess_collateral_rec_id1, \r\n" +
            "id_type_rptg_cpty2, \r\n" +
            "id_rptg_cpty2, \r\n" +
            "rptg_cpty_ctr2, \r\n" +
            "corporate_sector_id2, \r\n" +
            "nature_rptg_cpty2, \r\n" +
            "id_type_other_cpty2, \r\n" +
            "id_other_cpty2, \r\n" +
            "other_cpty_ctr2, \r\n" +
            "broker_id_type2, \r\n" +
            "broker_id2, \r\n" +
            "id_type_rpt_subm_ent2, \r\n" +
            "id_rpt_subm_ent2, \r\n" +
            "clearing_member_id_type2, \r\n" +
            "clearing_member_id2, \r\n" +
            "beneficiary_id_type2, \r\n" +
            "beneficiary_id2, \r\n" +
            "trading_capacity_id2, \r\n" +
            "counterparty_side_id2, \r\n" +
            "commercial_activity_id2, \r\n" +
            "clearing_threshold_id2, \r\n" +
            "contract_value_id2, \r\n" +
            "ccy_value_id2, \r\n" +
            "valuation_timestamp_id2, \r\n" +
            "valuation_type_id2, \r\n" +
            "collateralisation_id2, \r\n" +
            "collateral_portfolio_id2, \r\n" +
            "collateral_portfolio_code_id2, \r\n" +
            "collateral_date_id2, \r\n" +
            "initial_margin_post_id2, \r\n" +
            "ccy_initial_margin_post_id2, \r\n" +
            "variation_margin_post_id2, \r\n" +
            "ccy_variation_margin_post_id2, \r\n" +
            "initial_margin_rec_id2, \r\n" +
            "ccy_initial_margin_rec_id2, \r\n" +
            "variation_margin_rec_id2, \r\n" +
            "ccy_variation_margin_rec_id2, \r\n" +
            "excess_collateral_post_id2, \r\n" +
            "ccy_excess_collateral_post_id2, \r\n" +
            "excess_collateral_rec_id2, \r\n" +
            "ccy_excess_collateral_rec_id2, \r\n" +
            "delegation, \r\n" +
            "contract_type, \r\n" +
            "asset_class, \r\n" +
            "product_classification_type, \r\n" +
            "product_classification, \r\n" +
            "product_id_type, \r\n" +
            "product_id, \r\n" +
            "underlying_id_type, \r\n" +
            "underlying_id, \r\n" +
            "underlying_country, \r\n" +
            "notional_currency1, \r\n" +
            "notional_currency2, \r\n" +
            "deliverable_currency, \r\n" +
            "deliverable_currency2, \r\n" +
            "trade_id, \r\n" +
            "report_tracking_number, \r\n" +
            "complex_trade_component_id, \r\n" +
            "venue, \r\n" +
            "compression, \r\n" +
            "price, \r\n" +
            "price_notation, \r\n" +
            "price_ccy, \r\n" +
            "trim(to_char(notional_amount, '999999999999999.99')) notional_amount, \r\n" +
            "trim(to_char(price_multiplier, '999999999999999')) price_multiplier, \r\n" +
            "trim(to_char(quantity, '999999999999999')) quantity, \r\n" +
            "upfront_payment, \r\n" +
            "delivery_type, \r\n" +
            "execution_timestamp, \r\n" +
            "effective_date, \r\n" +
            "modification_date, \r\n" +
            "maturity_date, \r\n" +
            "termination_date, \r\n" +
            "settlement_date, \r\n" +
            "master_agreement_type, \r\n" +
            "master_agreement_version, \r\n" +
            "confirmation_timestamp, \r\n" +
            "confirmation_means, \r\n" +
            "clearing_obligation, \r\n" +
            "cleared, \r\n" +
            "clearing_timestamp, \r\n" +
            "ccp_id_type, \r\n" +
            "ccp_identification, \r\n" +
            "intragroup, \r\n" +
            "trim(to_char(fixed_rate_leg1,'999999999999999.99')) fixed_rate_leg1, \r\n" +
            "trim(to_char(fixed_rate_leg2,'999999999999999.99')) fixed_rate_leg2, \r\n" +
            "trim(to_char(fixed_rate_day_count1,'999999999999999.99')) fixed_rate_day_count1, \r\n" +
            "trim(to_char(fixed_rate_day_count2,'999999999999999.99')) fixed_rate_day_count2, \r\n" +
            "trim(to_char(fixed_rate_pay_freq1_time_per,'999999999999999.99')) fixed_rate_pay_freq1_time_per, \r\n" +
            "trim(to_char(fixed_rate_pay_freq1_mult,'999999999999999.99')) fixed_rate_pay_freq1_mult, \r\n" +
            "trim(to_char(fixed_rate_pay_freq2_time_per,'999999999999999.99')) fixed_rate_pay_freq2_time_per, \r\n" +
            "trim(to_char(fixed_rate_pay_freq2_mult,'999999999999999.99')) fixed_rate_pay_freq2_mult, \r\n" +
            "trim(to_char(float_rate_payfreq1_time_per,'999999999999999.99')) float_rate_payfreq1_time_per, \r\n" +
            "trim(to_char(float_rate_payfreq1_mult,'999999999999999.99')) float_rate_payfreq1_mult, \r\n" +
            "trim(to_char(float_rate_payfreq2_time_per,'999999999999999.99')) float_rate_payfreq2_time_per, \r\n" +
            "trim(to_char(float_rate_payfreq2_mult,'999999999999999.99')) float_rate_payfreq2_mult, \r\n" +
            "trim(to_char(float_rate_resetfreq1_time_per,'999999999999999.99')) float_rate_resetfreq1_time_per, \r\n" +
            "trim(to_char(float_rate_resetfreq1_mult,'999999999999999.99')) float_rate_resetfreq1_mult, \r\n" +
            "trim(to_char(float_rate_resetfreq2_time_per,'999999999999999.99')) float_rate_resetfreq2_time_per, \r\n" +
            "trim(to_char(float_rate_resetfreq2_mult,'999999999999999.99')) float_rate_resetfreq2_mult, \r\n" +
            "trim(to_char(float_rate_leg1,'999999999999999.99')) float_rate_leg1, \r\n" +
            "trim(to_char(float_rate_ref1_time_period,'999999999999999.99')) float_rate_ref1_time_period, \r\n" +
            "trim(to_char(float_rate_ref1_mult,'999999999999999.99')) float_rate_ref1_mult, \r\n" +
            "trim(to_char(float_rate_leg2,'999999999999999.99')) float_rate_leg2, \r\n" +
            "trim(to_char(float_rate_ref2_time_period,'999999999999999.99')) float_rate_ref2_time_period, \r\n" +
            "trim(to_char(float_rate_ref2_mult,'999999999999999.99')) float_rate_ref2_mult, \r\n" +
            "delivery_ccy2, \r\n" +
            "trim(to_char(exchange_rate1,'999999999999999.99')) exchange_rate1, \r\n" +
            "forward_rate, \r\n" +
            "quote_basis, \r\n" +
            "commodity_base, \r\n" +
            "commodity_details, \r\n" +
            "delivery_point, \r\n" +
            "interconnection_point, \r\n" +
            "load_type, \r\n" +
            "load_delivery_intervals, \r\n" +
            "delivery_start_date, \r\n" +
            "delivery_end_date, \r\n" +
            "trim(to_char(duration, '999999999999999')) duration, \r\n" +
            "trim(to_char(days_week, '999999999999999')) days_week, \r\n" +
            "delivery_capacity, \r\n" +
            "quantity_unit, \r\n" +
            "price_time_interval_quantities, \r\n" +
            "option_type, \r\n" +
            "exercise_style, \r\n" +
            "trim(to_char(strike_price,'999999999999999.99')) strike_price, \r\n" +
            "strike_price_notation, \r\n" +
            "underlying_maturity_date, \r\n" +
            "seniority, \r\n" +
            "reference_entity, \r\n" +
            "trim(to_char(freq_payment, '999999999999999')) freq_payment, \r\n" +
            "calculation_basis, \r\n" +
            "series, \r\n" +
            "version, \r\n" +
            "index_factor, \r\n" +
            "trim(to_char(tranche, '999999999999999')) tranche, \r\n" +
            "attachment_point, \r\n" +
            "detachment_point, \r\n" +
            "action_type, \r\n" +
            "fwlevel\r\n" +
            "FROM STG_FW_CUST";

    private static String newLine = "\r\n";
    private  static final int pr_type=6;//Forward_cust


    //todo la toate clasele astea se rescriu tabelele la fiecare rulare
    //todo am uitat sa sterg fwLog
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


        //todo get home path variable
        /*bovasigHome=System.getenv("HOME");
        if(bovasigHome==null){
            System.out.println("ENVIROMENT VARIABLE HOME NOT PRESENT!");
            return;
        }*/

        //todo arguments

        pnumelog="/u01/file_exchange/bovasig/FORWARD/LOGS/FORWARD_CUST_"+ REPORT_UTILS.currentDateFileName()+".log";
        if(args.length>=1){
            runType=args[0];//todo GSIT SAU TEST
            if(runType.equals("GSIT")){
                pnumelog="/u01/file_exchange/bovasig/FORWARD/LOGS/FORWARD_CUST_"+ REPORT_UTILS.currentDateFileName()+".log";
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
                    System.out.println("STARTED RUNNING FORWARD CUST PROCESS:"+processId);//daca nu il da, rulat manual => pun functii de luat aici

                }catch(Exception e){
                    System.out.println("NO PROCESS ID GIVEN TO FORWAD CUST!");
                }
            }
        }
        else{
            System.out.println("NO PROCESS ID GIVEN CORONA_FILES");
        }

        try {
            line="Info: "+"Forward cust started:"+" "+datacurenta+newLine;
            FileWriter fwLog=new FileWriter(pnumelog);
            pwLog=new PrintWriter(fwLog);
            pwLog.write(line);
            pwLog.flush();
        } catch (IOException e) {
            System.out.println("COULD NOT CREATED LOG FILE");
            e.printStackTrace();
            return;
        }

        //todo connection and get filepath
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
        //##MANUAL
        if(p.getStatus().equals("1")){
            //todo incepe procesarea
            try {//todo FUNCTIE PACHET
                String querry = "begin ? := FW_CONTRACTS_PKG.FW_NEWContracts_Customer(?); end;";//
                pstmt = (OracleCallableStatement) connection.prepareCall(querry);
                pstmt.registerOutParameter(1, OracleTypes.VARCHAR);
                pstmt.setNUMBER(2,new NUMBER(p.getId()));//ii da procesul
                pstmt.executeUpdate();

                String peroare = pstmt.getString(1);
                if (peroare != null && peroare.compareTo("OK") != 0) {
                    //connection.rollback();
                    datacurenta= REPORT_UTILS.formatdata();
                    pwLog.write("Error: In FW_CONTRACTS_PKG.FW_NEWContracts_Customer:"+peroare+" "+datacurenta+newLine);
                    pwLog.flush();
                    pwLog.close();
                    REPORT_UTILS.cleanup(connection,stmt,rs,pstmt);
                    return;
                }
                else{
                    //todo Succes pachet
                    datacurenta= REPORT_UTILS.formatdata();
                    pwLog.write("Info: Executed FW_CONTRACTS_PKG.FW_NEWContracts_Customer"+" "+datacurenta+newLine);
                    pwLog.flush();
                    //todo commit se face in pachet
                }
                pstmt.close();
            }catch(SQLException e) {
                datacurenta= REPORT_UTILS.formatdata();
                pwLog.write("Error: In corona_rep_pkg.corona_set"+" "+datacurenta+newLine);
                pwLog.write(REPORT_UTILS.getCustomStackTrace(e));
                pwLog.flush();
                pwLog.close();
                REPORT_UTILS.cleanup(connection,stmt,rs,pstmt);//face status 3 si eroare pachetul daca da sql exception
                return;
            }
        }

        REPORT_UTILS.updateProcessStatus(p.getId(),4,0,null,connection);


        filePath+=p.getBankDate()+"/";
        REPORT_UTILS.create_folder(filePath);


        try{

            stmt = connection.createStatement();
            rs = stmt.executeQuery(SELECT_QUERY);
            datacurenta= REPORT_UTILS.formatdata();
            pwLog.write("Info:  Reading STG_FW_CUST table"+" "+datacurenta+newLine);
            pwLog.flush();

            ResultSetMetaData metadata = rs.getMetaData();
            int columnCount = metadata.getColumnCount();
            String tableHeader = "";
            List<String> tableRows = new ArrayList<String>();
            String sep = ";";

            datacurenta= REPORT_UTILS.formatdata();
            pwLog.write("Info: Generating table header for csv file"+" "+datacurenta+newLine);
            pwLog.flush();

            tableHeader = "MESSAGE-REF;TR-TYP;SEQUENCE-NO;ID-TYPE-RPTG-CPTY1;ID-RPTG-CPTY1;RPTG-CPTY-CTR1;CORPORATE-SECTOR-ID1;NATURE-RPTG-CPTY1;ID-TYPE-OTHER-CPTY1;ID-OTHER-CPTY1;OTHER-CPTY-CTR1;BROKER-ID-TYPE1;BROKER-ID1;ID-TYPE-RPT-SUBM-ENT1;ID-RPT-SUBM-ENT1;CLEARING-MEMBER-ID-TYPE1;CLEARING-MEMBER-ID1;BENEFICIARY-ID-TYPE1;BENEFICIARY-ID1;TRADING-CAPACITY-ID1;COUNTERPARTY-SIDE-ID1;COMMERCIAL-ACTIVITY-ID1;CLEARING-THRESHOLD-ID1;CONTRACT-VALUE-ID1;CCY-VALUE-ID1;VALUATION-TIMESTAMP-ID1;VALUATION-TYPE-ID1;COLLATERALISATION-ID1;COLLATERAL-PORTFOLIO-ID1;COLLATERAL-PORTFOLIO-CODE-ID1;COLLATERAL-DATE-ID1;INITIAL-MARGIN-POST-ID1;CCY-INITIAL-MARGIN-POST-ID1;VARIATION-MARGIN-POST-ID1;CCY-VARIATION-MARGIN-POST-ID1;INITIAL-MARGIN-REC-ID1;CCY-INITIAL-MARGIN-REC-ID1;VARIATION-MARGIN-REC-ID1;CCY-VARIATION-MARGIN-REC-ID1;EXCESS-COLLATERAL-POST-ID1;CCY-EXCESS-COLLATERAL-POST-ID1;EXCESS-COLLATERAL-REC-ID1;CCY-EXCESS-COLLATERAL-REC-ID1;ID-TYPE-RPTG-CPTY2;ID-RPTG-CPTY2;RPTG-CPTY-CTR2;CORPORATE-SECTOR-ID2;NATURE-RPTG-CPTY2;ID-TYPE-OTHER-CPTY2;ID-OTHER-CPTY2;OTHER-CPTY-CTR2;BROKER-ID-TYPE2;BROKER-ID2;ID-TYPE-RPT-SUBM-ENT2;ID-RPT-SUBM-ENT2;CLEARING-MEMBER-ID-TYPE2;CLEARING-MEMBER-ID2;BENEFICIARY-ID-TYPE2;BENEFICIARY-ID2;TRADING-CAPACITY-ID2;COUNTERPARTY-SIDE-ID2;COMMERCIAL-ACTIVITY-ID2;CLEARING-THRESHOLD-ID2;CONTRACT-VALUE-ID2;CCY-VALUE-ID2;VALUATION-TIMESTAMP-ID2;VALUATION-TYPE-ID2;COLLATERALISATION-ID2;COLLATERAL-PORTFOLIO-ID2;COLLATERAL-PORTFOLIO-CODE-ID2;COLLATERAL-DATE-ID2;INITIAL-MARGIN-POST-ID2;CCY-INITIAL-MARGIN-POST-ID2;VARIATION-MARGIN-POST-ID2;CCY-VARIATION-MARGIN-POST-ID2;INITIAL-MARGIN-REC-ID2;CCY-INITIAL-MARGIN-REC-ID2;VARIATION-MARGIN-REC-ID2;CCY-VARIATION-MARGIN-REC-ID2;EXCESS-COLLATERAL-POST-ID2;CCY-EXCESS-COLLATERAL-POST-ID2;EXCESS-COLLATERAL-REC-ID2;CCY-EXCESS-COLLATERAL-REC-ID2;DELEGATION;CONTRACT-TYPE;ASSET-CLASS;PRODUCT-CLASSIFICATION-TYPE;PRODUCT-CLASSIFICATION;PRODUCT-ID-TYPE;PRODUCT-ID;UNDERLYING-ID-TYPE;UNDERLYING-ID;UNDERLYING-COUNTRY;NOTIONAL-CURRENCY1;NOTIONAL-CURRENCY2;DELIVERABLE-CURRENCY;DELIVERABLE-CURRENCY2;TRADE-ID;REPORT-TRACKING-NUMBER;COMPLEX-TRADE-COMPONENT-ID;VENUE;COMPRESSION;PRICE;PRICE-NOTATION;PRICE-CCY;NOTIONAL-AMOUNT;PRICE-MULTIPLIER;QUANTITY;UPFRONT-PAYMENT;DELIVERY-TYPE;EXECUTION-TIMESTAMP;EFFECTIVE-DATE;MODIFICATION-DATE;MATURITY-DATE;TERMINATION-DATE;SETTLEMENT-DATE;MASTER-AGREEMENT-TYPE;MASTER-AGREEMENT-VERSION;CONFIRMATION-TIMESTAMP;CONFIRMATION-MEANS;CLEARING-OBLIGATION;CLEARED;CLEARING-TIMESTAMP;CCP-ID-TYPE;CCP-IDENTIFICATION;INTRAGROUP;FIXED-RATE-LEG1;FIXED-RATE-LEG2;FIXED-RATE-DAY-COUNT1;FIXED-RATE-DAY-COUNT2;FIXED-RATE-PAY-FREQ1-TIME-PERIOD;FIXED-RATE-PAY-FREQ1-MULT;FIXED-RATE-PAY-FREQ2-TIME-PERIOD;FIXED-RATE-PAY-FREQ2-MULT;FLOATING-RATE-PAY-FREQ1-TIME-PERIOD;FLOATING-RATE-PAY-FREQ1-MULT;FLOATING-RATE-PAY-FREQ2-TIME-PERIOD;FLOATING-RATE-PAY-FREQ2-MULT;FLOATING-RATE-RESET-FREQ1-TIME-PERIOD;FLOATING-RATE-RESET-FREQ1-MULT;FLOATING-RATE-RESET-FREQ2-TIME-PERIOD;FLOATING-RATE-RESET-FREQ2-MULT;FLOATING-RATE-LEG1;FLOATING-RATE-REF1-TIME-PERIOD;FLOATING-RATE-REF1-MULT;FLOATING-RATE-LEG2;FLOATING-RATE-REF2-TIME-PERIOD;FLOATING-RATE-REF2-MULT;DELIVERY-CCY2;EXCHANGE-RATE1;FORWARD-RATE;QUOTE-BASIS;COMMODITY-BASE;COMMODITY-DETAILS;DELIVERY-POINT;INTERCONNECTION-POINT;LOAD-TYPE;LOAD-DELIVERY-INTERVALS;DELIVERY-START-DATE;DELIVERY-END-DATE;DURATION;DAYS-WEEK;DELIVERY-CAPACITY;QUANTITY-UNIT;PRICE-TIME-INTERVAL-QUANTITIES;OPTION-TYPE;EXERCISE-STYLE;STRIKE-PRICE;STRIKE-PRICE-NOTATION;UNDERLYING-MATURITY-DATE;SENIORITY;REFERENCE-ENTITY;FREQ-PAYMENT;CALCULATION-BASIS;SERIES;VERSION;INDEX-FACTOR;TRANCHE;ATTACHMENT-POINT;DETACHMENT-POINT;ACTION-TYPE;LEVEL";
            datacurenta= REPORT_UTILS.formatdata();
            pwLog.write("Info: Generating table content for csv file"+" "+datacurenta+newLine);
            pwLog.flush();
            while (rs.next()) {
                StringBuilder row = new StringBuilder(1024);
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
                codeMalt = rsMalt.getString("id_rptg_subm_ent1");
            }
            rsMalt.close();
            stmtMalt.close();

            StringBuilder sepBuilder = new StringBuilder(181);
            for(int i=1;i<=181;i++) {
                sepBuilder.append(';');
            }
            String sepMare = sepBuilder.toString();

            //todo SCRIE IN CSV
            String csvFileName = REPORT_UTILS.currentDateFileName() + "BOVMXTDELEGATELIVE1.csv";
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
                pw.write("R001" +sepMare);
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
            pwLog.write("Info: Csv file created"+filePath+ REPORT_UTILS.currentDateFileName()+"BOVMXTDELEGATELIVE1.csv "+datacurenta+newLine);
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