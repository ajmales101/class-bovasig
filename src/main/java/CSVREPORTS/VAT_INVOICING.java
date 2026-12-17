package CSVREPORTS;

import UTILS.Process;
import UTILS.ProgressReporter;
import UTILS.REPORT_UTILS;
import oracle.jdbc.OracleCallableStatement;
import oracle.jdbc.OracleTypes;
import oracle.sql.NUMBER;
import org.w3c.dom.Document;
import org.w3c.dom.Element;
import org.w3c.dom.Node;

import javax.xml.parsers.DocumentBuilder;
import javax.xml.parsers.DocumentBuilderFactory;
import javax.xml.transform.OutputKeys;
import javax.xml.transform.Transformer;
import javax.xml.transform.TransformerException;
import javax.xml.transform.TransformerFactory;
import javax.xml.transform.dom.DOMSource;
import javax.xml.transform.stream.StreamResult;

import java.io.File;
import java.io.FileWriter;
import java.io.IOException;
import java.io.PrintWriter;
import java.sql.*;
import java.text.DecimalFormat;
import java.text.ParseException;
import java.text.SimpleDateFormat;
import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.Properties;
import java.util.Set;


//genereaza fiscal receipts(bon fiscal) si tax invoices(factura)
//trebuie sa i se dea un id de proces sau il ia pe ultimu de tipu asta cu status 3(Pachet rulat, da nu are pachet deci se insereaza direct cu status 3)
public class VAT_INVOICING {

    public  static final String sPathDev = "select pr_valoare2_EN from bv_parametrii where pr_nume='VAT_OUTPUT_DIR' and pr_valoare1_en='dev'";
    public  static final String sPathUat = "select pr_valoare2_EN from bv_parametrii where pr_nume='VAT_OUTPUT_DIR' and pr_valoare1_en='uat'";
    public  static final String sPathProd = "select pr_valoare2_EN from bv_parametrii where pr_nume='VAT_OUTPUT_DIR' and pr_valoare1_en='prod'";

    //face join ca sa nu am 2 whileuri ( E apelat un pachet care umple vat_Statmenets si vat transactions)
    /*private static String sql= "select t.STMT_ID,t.CUST_NO,t.INV_TYPE,t.INV_RECPT_NO,t.CLIENT_NAME,t.CLIENT_ADR_1,t.CLIENT_ADR_2,t.CLIENT_ADR_3\n" +
            ",t.CLIENT_ADR_4,t.CLIENT_COUNTRY,t.BRANCH_NAME,t.VAT_NO,t.SUB_TOTAL,t.TOTAL,t.VAT\n" +
            ",t1.AC_ENTRY_SR_NO,t1.TRN_REF_NO,t1.SERVICE_DATE,t1.SERVICE_DESCRIPTION,t1.CATEGORY_OF_SERVICE,\n" +
            "t1.LCY_AMT_INC_VAT*t1.QUANTITY as LCY_AMT_INC_VAT,t1.LCY_AMT_EX_VAT*t1.QUANTITY as LCY_AMT_EX_VAT,t1.LCY_VAT_AMT*t1.QUANTITY as LCY_VAT_AMT ,t1.QUANTITY,t1.VAT_RATE\n" +
            "       from VAT_STATEMENTS t\n" +
            "INNER JOIN STG_VAT_TRANSACTIONS t1 on t.STMT_ID=t1.STMT_ID\n" +
            "where t.PROCESS_ID=? and t.STATUS=1 order by t.stmt_id asc";*/

    private static String sql=" select a.ID_STMT as STMT_ID,c.cust_no,c.Inv_Type,c.inv_recpt_no,c.client_name,c.client_adr_1\n" +
            " ,c.client_adr_2,c.client_adr_3,c.client_adr_4,c.client_country,c.branch_name,c.Vat_No,c.sub_total,c.total,c.vat\n" +
            " ,d.ac_entry_sr_no,d.trn_ref_no,d.service_date,d.service_description,d.category_of_service,d.LCY_AMT_INC_VAT*d.QUANTITY as LCY_AMT_INC_VAT\n" +
            " ,d.LCY_AMT_EX_VAT*d.QUANTITY as LCY_AMT_EX_VAT,d.LCY_VAT_AMT*d.QUANTITY as LCY_VAT_AMT ,d.QUANTITY,d.VAT_RATE,d.trn_id\n" +
            "  FROM VAT_TRANSACTION_STATEMENT a \n" +
            "  INNER JOIN VAT_STATEMENTS c on a.id_stmt=c.stmt_id \n" +
            "  INNER JOIN STG_VAT_TRANSACTIONS d ON a.id_trn=d.trn_id\n" +
            " where c.process_id=? and c.status=1 order by id_stmt asc";

    //update pe tabelu lor (PT CELE CU HOLDERI NU ARE ROST) — schema resolved dynamically via REPORT_UTILS.getSchemaName(conn)
    public static String updateStatement = "update FCUBS.VATB_DAILY_LOG t set t.inv_status='G'\n" +
            "         where t.cust_no=? and t.inv_type=? and t.inv_recpt_no=?\n"; //sa puna G in loc de N

    //update pe tabelu nostru
    public static String updateStatement2="update VAT_STATEMENTS t set t.STATUS=3 WHERE t.process_id=?\n";

    private static String newLine = "\r\n";
    private static final int pr_type=14;

    public static void main(String[] args){

        //Logging
        String line="";
        String datacurenta= REPORT_UTILS.formatdata();
        PrintWriter pwLog=null;
        String filePath="";
        String pnumelog="";
        String enviroment="";//TEST SAU GSIT
        long processId=-1;
        Process p=null;//datele procesului (contine data bancara)

        //Database
        Statement stmt=null;
        PreparedStatement pstmt1=null;
        ResultSet rs=null;
        OracleCallableStatement opstmt=null;
        Connection connection = null;
        Properties properties=null;//properietati conexiune

        //Adresa banca
        LinkedHashMap<String,String> adresa=null;

        pnumelog= "/u01/file_exchange/bovasig/XmlOutput/LOGS/" + "VAT" + REPORT_UTILS.currentDateLogName() + ".log";
        if(args.length>=1){
            enviroment=args[0];//todo GSIT SAU TEST
            if(!enviroment.equals("GSIT") && !enviroment.equals("TEST")&& !enviroment.equals("DEV")){
                System.out.println("Enviroment must be GSIT OR TEST or DEV");
                return;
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
                    System.out.println("STARTED VAT INVOICING PROCESS:"+processId);

                }catch(Exception e){
                    System.out.println("NO PROCESS ID GIVEN TO VAT INVOICING!");
                }
            }
        }
        else{
            System.out.println("NO PROCESS ID GIVEN VAT INVOICING");
        }

        //todo Log
        try {
            line = "Info: " + "VAT INVOICING started:" + " " + datacurenta + newLine;
            FileWriter fwLog = new FileWriter(pnumelog);
            pwLog = new PrintWriter(fwLog);
            pwLog.write(line);
            pwLog.flush();
        } catch (IOException e) {
            e.printStackTrace();
            return;
        }
        datacurenta = REPORT_UTILS.formatdata();
        pwLog.write("Info: Parsing initaplicbovasig.xml " + " " + datacurenta + newLine);
        pwLog.flush();
        try {
            System.out.println(enviroment);
            if (enviroment.equals("GSIT")) {
                properties = REPORT_UTILS.parseInitXml("../initaplicbovasig_gsit.xml");
            }
            if(enviroment.equals("TEST")){

                properties = REPORT_UTILS.parseInitXml("../initaplicbovasig_test.xml");
            }
            if(enviroment.equals("DEV")){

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
        //todo conexiune db
        datacurenta = REPORT_UTILS.formatdata();
        pwLog.write("Info: Connecting to database " + " " + datacurenta + newLine);
        pwLog.flush();
        try {
            connection = REPORT_UTILS.getDatabaseConnection(properties.get("database").toString(),properties.get("username").toString(),properties.get("password").toString(), properties.get("ip").toString(), properties.get("port").toString());
        } catch (Exception e) {
            datacurenta = REPORT_UTILS.formatdata();
            pwLog.write("Error: Connecting to Oracle database " + datacurenta + newLine);
            pwLog.write(REPORT_UTILS.getCustomStackTrace(e));
            pwLog.flush();
            pwLog.close();
            REPORT_UTILS.cleanup(connection, stmt, rs, opstmt);
            return;
        }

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
                System.out.println(filePath);
            }
            stmt.close();
            rs.close();
        }catch (SQLException e){
            datacurenta = REPORT_UTILS.formatdata();
            pwLog.write("Error: Getting File_Path " + datacurenta + newLine);
            pwLog.write(REPORT_UTILS.getCustomStackTrace(e));
            pwLog.flush();
            pwLog.close();
            REPORT_UTILS.cleanup(connection, stmt, rs, opstmt);
            return;
        }
        //todo get process status (Trebuie sa ruleze pachetul daca nu are status 3)
        try {
            p=REPORT_UTILS.getProcessToRun(connection,pr_type,processId);//ia ultimul proces de tipu asta sau fix asta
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
            REPORT_UTILS.cleanup(connection,stmt,rs,opstmt);
            return;

        }
        System.out.println(p.toString());
        if (!"1".equals(p.getStatus())) {
            REPORT_UTILS.updateProcessStatus(p.getId(),4,0,null,connection);//CLASA IN PROCESARE
        }
        datacurenta = REPORT_UTILS.formatdata();
        pwLog.write("Info: Getting Bank Info " + " " + datacurenta + newLine);
        pwLog.flush();
        //todo get back info
        try {
            adresa=REPORT_UTILS.getAdresaBanca(connection);
        }catch (Exception e){
            datacurenta = REPORT_UTILS.formatdata();
            pwLog.write("Error: Getting Bank Info " + datacurenta + newLine);
            pwLog.write(REPORT_UTILS.getCustomStackTrace(e));
            pwLog.flush();
            pwLog.close();
            REPORT_UTILS.cleanup(connection, stmt, rs, opstmt);
            return;
        }
        //todo Creare extrase
        datacurenta= REPORT_UTILS.formatdata();
        line="Info: "+"Creating VAT folder started. "+datacurenta+newLine;
        pwLog.write(line);
        pwLog.flush();


        String pathReceipts=filePath+p.getBankDate()+"/FiscalReceipts/";
        String pathVATInvoices=filePath+p.getBankDate()+"/TaxInvoices/";

        REPORT_UTILS.create_folder(filePath);
        REPORT_UTILS.create_folder(filePath+p.getBankDate()+"/");
        //REPORT_UTILS.create_folder(filePath+"FiscalReceipts/");
        REPORT_UTILS.create_folder(pathReceipts);
        //REPORT_UTILS.create_folder(filePath+"TaxInvoices/");
        REPORT_UTILS.create_folder(pathVATInvoices);

        try {
            REPORT_UTILS.golesteDirector(pathReceipts,null);
            REPORT_UTILS.golesteDirector(pathVATInvoices,null);
        }catch(Exception e)
        {
            datacurenta= REPORT_UTILS.formatdata();
            pwLog.write("Error : Could not delete the content of: "+pathReceipts+" || "+pathVATInvoices+datacurenta+newLine);
            pwLog.write(REPORT_UTILS.getCustomStackTrace(e));
            pwLog.flush();
            pwLog.close();
            String errMsg=e.getMessage();//sa ia si linia e.getStackTrace()[0].toString()+" "+
            REPORT_UTILS.updateProcessStatus(p.getId(),10,1,errMsg,connection);
            REPORT_UTILS.cleanup(connection,stmt,rs,opstmt);
            return;
        }
        System.out.println("A creat folderele necesare");
        System.out.println(pathVATInvoices);
        System.out.println(pathReceipts);

        datacurenta = REPORT_UTILS.formatdata();
        pwLog.write("Info: Started generating files " + " " + datacurenta + newLine);
        pwLog.flush();
        //todo try mare
        try{


            //daca nu are pachetul rulat
            if(p.getStatus().equals("1")) {
                System.out.println("Apelare Pachet");
                datacurenta= REPORT_UTILS.formatdata();
                pwLog.write("Info: STARTED vat_rep_pkg.prepare_statements, process id: "+p.getId()+" "+datacurenta+newLine);
                pwLog.flush();

                String querry = "begin ? := vat_rep_pkg.prepare_statements(?); end;";//face status 3 insereaza in statements pt procesu asta si in stg transactions
                opstmt=null;
                opstmt = (OracleCallableStatement) connection.prepareCall(querry);
                opstmt.registerOutParameter(1, OracleTypes.VARCHAR);
                opstmt.setNUMBER(2,new NUMBER(p.getId()));
                opstmt.executeUpdate();

                String peroare = opstmt.getString(1);

                if (peroare != null && peroare.compareTo("OK") != 0) {
                    datacurenta= REPORT_UTILS.formatdata();
                    pwLog.write("Error: In vat_rep_pkg.prepare_statements, process id: "+p.getId()+" :"+peroare+" "+datacurenta+newLine);
                    pwLog.flush();
                    throw new Exception(" In vat_rep_pkg.prepare_statements, process id: " + p.getId() + " :" + peroare);
                }
                else{
                    //todo Succes pachet 1
                    datacurenta= REPORT_UTILS.formatdata();
                    System.out.println("A fost apelat pachet cu suscces");
                    pwLog.write("Info: Executed vat_rep_pkg.prepare_statements, process id: "+p.getId()+",  "+datacurenta+newLine);
                    pwLog.flush();
                    p.setStatus("3");//setez statusul 3 daca pachetul returneaza OK
                    REPORT_UTILS.updateProcessStatus(p.getId(),4,0,null,connection);//CLASA IN PROCESARE
                }
                opstmt.close();
            }
            System.out.println("Incepe Generarea");

            pstmt1=connection.prepareStatement(sql);
            int totalVatStatements = -1;
            try (PreparedStatement countStmt = connection.prepareStatement(
                    "select count(distinct stmt_id) from bv_vat_statements where process_id=? and status=1")) {
                countStmt.setLong(1, p.getId());
                try (ResultSet countRs = countStmt.executeQuery()) {
                    if (countRs.next()) {
                        totalVatStatements = countRs.getInt(1);
                    }
                }
            } catch (SQLException ignored) {
                totalVatStatements = -1;
            }
            int completedVatFiles = 0;
            ProgressReporter.generationPhaseStart(totalVatStatements, filePath + p.getBankDate());

            pstmt1.setFetchSize(500);
            pstmt1.setLong(1,p.getId());
            rs=pstmt1.executeQuery();

            //alt mod de a scrie un xml
            DocumentBuilderFactory docFactory = DocumentBuilderFactory.newInstance();
            DocumentBuilder docBuilder = docFactory.newDocumentBuilder();//folosit sa creeze un document
            TransformerFactory transformerFactory = TransformerFactory.newInstance();
            //transformer scrie fiesierul practic

            Transformer transformer = transformerFactory.newTransformer();
            transformer.setOutputProperty(OutputKeys.INDENT, "yes");
            transformer.setOutputProperty(OutputKeys.METHOD, "xml");
            transformer.setOutputProperty("{http://xml.apache.org/xslt}indent-amount", "4");
            transformer.setOutputProperty(OutputKeys.STANDALONE,"yes");
            transformer.setOutputProperty(OutputKeys.ENCODING, "UTF-8");

            long stmt_id=-1;
            long prev_stmt_id=-1;
            VatStatement statement=null;
            VatStatement statement_prec=null;
            ArrayList<StgVatTransactions> t=new ArrayList();
            String path=pathReceipts;

            //todo ordonat dupa stmtid
            while(rs.next()) {
                stmt_id=rs.getLong("stmt_id");

                statement=new VatStatement();
                statement.setStmtId(stmt_id);
                statement.setCustNo(rs.getString("CUST_NO"));
                statement.setClientName(REPORT_UTILS.replaceCharacter(rs.getString("CLIENT_NAME")));
                statement.setClientAdr1(REPORT_UTILS.replaceCharacter(rs.getString("CLIENT_ADR_1")));
                statement.setClientAdr2(REPORT_UTILS.replaceCharacter(rs.getString("CLIENT_ADR_2")));
                statement.setClientAdr3(REPORT_UTILS.replaceCharacter(rs.getString("CLIENT_ADR_3")));
                statement.setClientAdr4(REPORT_UTILS.replaceCharacter(rs.getString("CLIENT_ADR_4")));
                statement.setClientCountry(REPORT_UTILS.replaceCharacter(rs.getString("CLIENT_COUNTRY")));
                statement.setInvType(rs.getString("INV_TYPE"));
                statement.setInvRecptNo(rs.getInt("INV_RECPT_NO"));
                statement.setVatNo(rs.getString("VAT_NO"));
                statement.setBranchName(REPORT_UTILS.replaceCharacter(rs.getString("BRANCH_NAME")));
                statement.setSubTotal(rs.getDouble("SUB_TOTAL"));
                statement.setTotal(rs.getDouble("TOTAL"));
                statement.setVat(rs.getDouble("VAT"));
                //statement.setHolderStatement(rs.getString("holder_trn_id")!=null);


                //todo generez cand se schimba statement
                if(stmt_id!=prev_stmt_id && prev_stmt_id!=-1){//genereaza pentru precedentul si tranzactiile care sunt in arraylist

                    if(statement_prec.getInvType().equals("R")){
                        path=pathReceipts;
                    }
                    else{
                        path=pathVATInvoices;
                    }
                    //generate_file
                    String vatFileName = statement_prec.getCustNo() + "_" + (statement_prec.getInvType().equals("R") ? "FISCAL RECEIPT" : "VAT INVOICE").replaceAll(" ", "_") + "_" + String.valueOf(statement_prec.getInvRecptNo()) + "_" + REPORT_UTILS.currentDateLogName() + ".xml";
                    ProgressReporter.generationFileStart(vatFileName, path, statement_prec.getCustNo(), completedVatFiles, totalVatStatements);
                    generateVatFile(connection,docBuilder,transformer,statement_prec,t,p.getBankDate(),path,
                            adresa);
                    completedVatFiles++;
                    File generatedVat = new File(path + vatFileName);
                    ProgressReporter.generationFileDone(vatFileName, path, statement_prec.getCustNo(), t.size(),
                            generatedVat.exists() ? generatedVat.length() : -1L, completedVatFiles, totalVatStatements);
                    t.clear();
                }
                //todo adauga tranzactii pt statement
                StgVatTransactions v=new StgVatTransactions();
                v.setTrnId(rs.getLong("trn_id"));
                v.setAcEntrySrNo(rs.getString("AC_ENTRY_SR_NO"));
                v.setTrnRefNo(rs.getString("TRN_REF_NO"));
                v.setServiceDate(rs.getString("SERVICE_DATE"));
                v.setServiceDescription(REPORT_UTILS.replaceCharacter(rs.getString("SERVICE_DESCRIPTION")));
                v.setCategoryOfService(rs.getString("CATEGORY_OF_SERVICE"));
                v.setQuantity(rs.getInt("QUANTITY"));
                v.setLcyAmtIncVat(rs.getDouble("LCY_AMT_INC_VAT"));
                v.setLcyAmtExVat(rs.getDouble("LCY_AMT_EX_VAT"));
                v.setLcyVatAmt(rs.getDouble("LCY_VAT_AMT"));
                v.setVatRate(rs.getString("VAT_RATE"));
                t.add(v);

                prev_stmt_id=stmt_id;
                statement_prec=statement;
            }
            //Daca au mai ramas tranzactii
            if(!t.isEmpty()){

                if(statement_prec.getInvType().equals("R")){
                    path=pathReceipts;
                }
                else{
                    path=pathVATInvoices;
                }
                String vatFileName = statement_prec.getCustNo() + "_" + (statement_prec.getInvType().equals("R") ? "FISCAL RECEIPT" : "VAT INVOICE").replaceAll(" ", "_") + "_" + String.valueOf(statement_prec.getInvRecptNo()) + "_" + REPORT_UTILS.currentDateLogName() + ".xml";
                ProgressReporter.generationFileStart(vatFileName, path, statement_prec.getCustNo(), completedVatFiles, totalVatStatements);
                generateVatFile(connection,docBuilder,transformer,statement_prec,t,p.getBankDate(),path,
                        adresa);
                completedVatFiles++;
                File generatedVat = new File(path + vatFileName);
                ProgressReporter.generationFileDone(vatFileName, path, statement_prec.getCustNo(), t.size(),
                        generatedVat.exists() ? generatedVat.length() : -1L, completedVatFiles, totalVatStatements);
                t.clear();
            }
            ProgressReporter.generationPhaseDone(completedVatFiles, totalVatStatements);
            //update statements cand termina tot
            try (PreparedStatement pstmt = connection.prepareStatement(updateStatement2)) {
                pstmt.setLong(1, p.getId());
                pstmt.executeUpdate();
            }
            connection.commit();

            REPORT_UTILS.updateProcessStatus(p.getId(), 10, 0,null, connection);
            datacurenta = REPORT_UTILS.formatdata();
            pwLog.write("Info: Done " + " " + datacurenta + newLine);
            pwLog.flush();
            pwLog.close();
            REPORT_UTILS.packageFiles("VAT",filePath+p.getBankDate(),"BATCH");
            System.out.println("DONE");
            REPORT_UTILS.cleanup(connection, stmt, rs, opstmt);

        }catch (Exception e){

            String errMsg=e.getMessage();//sa ia si linia
            REPORT_UTILS.updateProcessStatus(p.getId(),10,1,errMsg,connection);
            REPORT_UTILS.cleanup(connection, stmt, rs, opstmt);
            datacurenta= REPORT_UTILS.formatdata();
            pwLog.write("Error: "+datacurenta+newLine);
            pwLog.write(REPORT_UTILS.getCustomStackTrace(e));
            pwLog.flush();
            pwLog.close();
        }
        finally {
            try {
                if(rs != null) rs.close();
                if(pstmt1!=null)pstmt1.close();
                if(stmt != null)  stmt.close();
                if(opstmt != null)  opstmt.close();
                if(connection!=null) connection.close();
            }
            catch (SQLException e){
                e.printStackTrace();
            }
        }
    }
    //todo functie care genereaza un fisier xml cand i se dau toate datele necesare

    private static  void generateVatFile(Connection conn,DocumentBuilder d,Transformer t,VatStatement s,ArrayList<StgVatTransactions> transactions,String date,String filePath,
                                         LinkedHashMap<String,String> bankAdress) throws Exception{

        //todo scrie extrasul (JAVA DOM CREATE XML)
        Document doc=d.newDocument();//document builder folosit sa creeze un document
        doc.setXmlStandalone(true);
        //todo IMPORTANT TRANSFORM O SA DEA CRASH DACA II DAI UN ELEMENT NULL,


        //Root of the root
        Element rootRootElement=doc.createElement("Statements");
        doc.appendChild(rootRootElement);

        //Root element
        Element rootElement=doc.createElement("Statement");
        rootRootElement.appendChild(rootElement);
        // DecimalFormat df = new DecimalFormat("0.00");//String.format("%.2f", 1.23456);

        rootElement.appendChild(createXmlTagElement(doc,"invoice_type",(s.getInvType().equals("R")?"FISCAL RECEIPT":"VAT INVOICE")));
        try {
            rootElement.appendChild(createXmlTagElement(doc,"date",new SimpleDateFormat("dd-MM-yyyy").format(new SimpleDateFormat("yyyyMMdd").parse(date))));//data bancara a procesului
        } catch (ParseException e) {
            e.printStackTrace();
        }
        rootElement.appendChild(createXmlTagElement(doc,"no",String.valueOf(s.getInvRecptNo())));

        Element bankElement=doc.createElement("bank");//date despre banca
        //start bank adress
        Set<String> chei = bankAdress.keySet();
        for (String i : chei) {
            bankElement.appendChild(createXmlTagElement(doc,i,bankAdress.get(i)));
        }
        rootElement.appendChild(bankElement);
        //end back adress

        rootElement.appendChild(createXmlTagElement(doc,"branch",s.getBranchName()));//branch code
        //start Customer
        Element customerElement=doc.createElement("customer");//bill to:
        customerElement.appendChild(createXmlTagElement(doc,"CLIENT_NAME",s.getClientName()));
        customerElement.appendChild(createXmlTagElement(doc,"CLIENT_ADRESS_1",s.getClientAdr1()));
        customerElement.appendChild(createXmlTagElement(doc,"CLIENT_ADRESS_2",s.getClientAdr2()));
        customerElement.appendChild(createXmlTagElement(doc,"CLIENT_ADRESS_3",s.getClientAdr3()));
        customerElement.appendChild(createXmlTagElement(doc,"CLIENT_ADRESS_4",s.getClientAdr4()));
        customerElement.appendChild(createXmlTagElement(doc,"COUNTRY",s.getClientCountry()));
        //if(!s.getVatNo().equals("")){
        //customerElement.appendChild(createXmlTagElement(doc,"VAT_REG_NO",s.getVatNo()));
        customerElement.appendChild(createXmlTagElement(doc,"VAT_REG_NO",(s.getInvType().equals("R")?"":s.getVatNo())));
        //should allways be null for fiscal receipts

        // }
        rootElement.appendChild(customerElement);
        //end customer

        //todo de calculat
        Element summaryElement=doc.createElement("summary");
        Element sub_totalElement=doc.createElement("SUB_TOTAL");
        sub_totalElement.appendChild(
                doc.createTextNode
                        (
                                String.format("%.2f",s.getSubTotal())
                        )
        );
        summaryElement.appendChild(sub_totalElement);
        Element totalvatElement=doc.createElement("VAT");
        totalvatElement.appendChild(
                doc.createTextNode
                        (
                                String.format("%.2f",s.getVat())
                        )
        );
        summaryElement.appendChild(totalvatElement);
        Element totalElement=doc.createElement("TOTAL");
        totalElement.appendChild(
                doc.createTextNode
                        (
                                String.format("%.2f",s.getTotal())
                        )
        );
        summaryElement.appendChild(totalElement);
        rootElement.appendChild(summaryElement);

        //todo SCRIE TRANZACTIILE DINTR-UN EXTRAS
        String inv_status=null;
        Element vatElement=doc.createElement("vat");
        //todo vat contine toate tranzactiile
        Element tmp=null;
        for(StgVatTransactions i:transactions){

            //todo o tranzactie
            tmp=doc.createElement("transaction");
            tmp.appendChild(createXmlTagElement(doc,"service_date",i.getServiceDate()));//e null nu stiu ce sa pun
            tmp.appendChild(createXmlTagElement(doc,"transaction_number",i.getTrnRefNo()));//pun trn ref no nu stiu daca e bine
            tmp.appendChild(createXmlTagElement(doc,"service_description",i.getServiceDescription()));//cred ca e bine
            //tmp.appendChild(createXmlTagElement(doc,"service_category",i.getServiceCategory()));//product code
            tmp.appendChild(createXmlTagElement(doc,"qty",String.valueOf(i.getQuantity())));//cantitate servici
            tmp.appendChild(createXmlTagElement(doc,"unit_price_excl_vat",//sume
                    String.format("%.2f", i.getLcyAmtExVat())));
            tmp.appendChild(createXmlTagElement(doc,"unit_price_incl_vat",
                    String.format("%.2f",i.getLcyAmtIncVat())));
            tmp.appendChild(createXmlTagElement(doc,"vat_rate",i.getVatRate()));
            tmp.appendChild(createXmlTagElement(doc,"total_incl_vat",
                    String.format("%.2f",i.getLcyAmtIncVat()*i.getQuantity())));
            //todo adauga tranzactie
            vatElement.appendChild(tmp);
        }
        //todo adauga lista de tranzactii
        rootElement.appendChild(vatElement);


        //todo Scrie fisier
        File outputFile = new File(filePath+s.getCustNo()+"_"+(s.getInvType().equals("R")?"FISCAL RECEIPT":"VAT INVOICE").replaceAll(" ","_")+"_"+String.valueOf(s.getInvRecptNo())+"_"+REPORT_UTILS.currentDateLogName()+".xml");
        DOMSource source = new DOMSource(doc);
        StreamResult result = new StreamResult(outputFile);
        t.transform(source, result);
        /*Java DOM uses a Transformer to generate the XML file. It is called transformer, because it can also transform the document with XSLT language. In our case, we only write to the XML file. */

        // Output to console for testing
        //StreamResult consoleResult = new StreamResult(System.out);
        //t.transform(source, consoleResult);


        String fcubsSchema = "FCUBS";
        try {
            fcubsSchema = REPORT_UTILS.getSchemaName(conn);
        } catch (Exception ignored) {
            fcubsSchema = "FCUBS";
        }
        String dynamicUpdateSql = "update " + fcubsSchema + ".VATB_DAILY_LOG t set t.inv_status='G'\n" +
                "         where t.cust_no=? and t.inv_type=? and t.inv_recpt_no=?\n";
        PreparedStatement pstmt = conn.prepareStatement(dynamicUpdateSql);
        pstmt.setString(1, s.getCustNo());
        pstmt.setString(2, s.getInvType());
        pstmt.setInt(3, s.getInvRecptNo());
        pstmt.executeUpdate();
        pstmt.close();
        conn.commit();

    }

    //Functii generale pt scriere de fisiere xml
    public static Node createXmlTagElement(Document doc,String numeTag,String valoareTag){
        Element node=doc.createElement(numeTag);
        node.appendChild(doc.createTextNode(valoareTag));
        return node;
    }

    public static class VatStatement {

        //todo clasa model pt un statement vat
        private long stmtId=-1;
        private long processId=-1;
        private int status=0;
        private int nrTransactions=0;
        private String custNo="";
        private String invType="";
        private int invRecptNo=1;
        private double subTotal=0;
        private double vat=0;
        private double total=0;
        private String clientName="";
        private String clientAdr1="";
        private String clientAdr2="";
        private String clientAdr3="";
        private String clientAdr4="";
        private String clientCountry="";
        private String branchName="";
        private String vatNo="";
        // private boolean holderStatement=false;


        public VatStatement(){

        }

        public VatStatement(long stmtId, long processId, int status, int nrTransactions, String custNo, String invType, int invRecptNo, double subTotal, double vat, double total, String clientName, String clientAdr1, String clientAdr2, String clientAdr3, String clientAdr4, String clientCountry, String branchName, String vatNo/*,long holderTrnId*/) {

            this.stmtId = stmtId;
            this.processId = processId;
            this.status = status;
            this.nrTransactions = nrTransactions;
            this.custNo = custNo==null?"":custNo;
            this.invType = invType==null?"":invType;
            this.invRecptNo = invRecptNo;
            this.subTotal = subTotal;
            this.vat = vat;
            this.total = total;
            this.clientName = clientName==null?"":clientName;

            this.clientAdr1 = clientAdr1==null?"":clientAdr1;
            this.clientAdr2 = clientAdr2==null?"":clientAdr2;
            this.clientAdr3 = clientAdr3==null?"":clientAdr3;
            this.clientAdr4 = clientAdr4==null?"":clientAdr4;
            this.clientCountry = clientCountry==null?"":clientCountry;
            this.branchName = branchName==null?"":branchName;
            this.vatNo = vatNo==null?"":vatNo;
            //this.holderStatement=holderTrnId==0?false:true;
        }

        /*public void setHolderStatement(boolean holderStatement) {
            this.holderStatement = holderStatement;
        }

        public boolean isHolderStatement() {
            return holderStatement;
        }*/

        public long getStmtId() {
            return stmtId;
        }

        public void setStmtId(long stmtId) {
            this.stmtId = stmtId;
        }

        public long getProcessId() {
            return processId;
        }

        public void setProcessId(long processId) {
            this.processId = processId;
        }

        public int getStatus() {
            return status;
        }

        public void setStatus(int status) {
            this.status = status;
        }

        public int getNrTransactions() {
            return nrTransactions;
        }

        public void setNrTransactions(int nrTransactions) {
            this.nrTransactions = nrTransactions;
        }

        public String getCustNo() {
            return custNo;
        }

        public void setCustNo(String custNo) {
            this.custNo = custNo==null?"":custNo;
        }

        public String getInvType() {
            return invType;
        }

        public void setInvType(String invType) {
            this.invType = invType==null?"":invType;
        }

        public int getInvRecptNo() {
            return invRecptNo;
        }

        public void setInvRecptNo(int invRecptNo) {
            this.invRecptNo = invRecptNo;
        }

        public double getSubTotal() {
            return subTotal;
        }

        public void setSubTotal(double subTotal) {
            this.subTotal = subTotal;
        }

        public double getVat() {
            return vat;
        }

        public void setVat(double vat) {
            this.vat = vat;
        }

        public double getTotal() {
            return total;
        }

        public void setTotal(double total) {
            this.total = total;
        }

        public String getClientName() {
            return clientName;
        }

        public void setClientName(String clientName) {
            this.clientName = clientName==null?"":clientName;;
        }

        public String getClientAdr1() {
            return clientAdr1;
        }

        public void setClientAdr1(String clientAdr1) {
            this.clientAdr1 = clientAdr1==null?"":clientAdr1;
        }

        public String getClientAdr2() {
            return clientAdr2;
        }

        public void setClientAdr2(String clientAdr2) {
            this.clientAdr2 = clientAdr2==null?"":clientAdr2;
        }

        public String getClientAdr3() {
            return clientAdr3;
        }

        public void setClientAdr3(String clientAdr3) {
            this.clientAdr3 = clientAdr3==null?"":clientAdr3;
        }

        public String getClientAdr4() {
            return clientAdr4;
        }

        public void setClientAdr4(String clientAdr4) {
            this.clientAdr4 = clientAdr4==null?"":clientAdr4;
        }

        public String getClientCountry() {
            return clientCountry;
        }

        public void setClientCountry(String clientCountry) {
            this.clientCountry = clientCountry==null?"":clientCountry;
        }

        public String getBranchName() {
            return branchName;
        }

        public void setBranchName(String branchName) {
            this.branchName = branchName==null?"":branchName;
        }

        public String getVatNo() {
            return vatNo;
        }

        public void setVatNo(String vatNo) {
            this.vatNo = vatNo==null?"":vatNo;
        }
    }
    public static class StgVatTransactions {

        //clasa model pt tranzactie vat din statement VAT
        private String invType="";
        private int invRecptNo=1;
        private String branchName="";
        private String acEntrySrNo="";
        private String serviceDate="";
        private String serviceDescription="";
        private String categoryOfService="";
        private double lcyAmtIncVat=0;
        private double lcyAmtExVat=0;
        private double lcyVatAmt=0;
        private int quantity=0;
        private String trnRefNo="";
        private String vatRate="";
        private String custNo="";
        private long trnId=-1;

        public StgVatTransactions(){

        }

        public StgVatTransactions(long trnId,String invType, int invRecptNo, String branchName, String acEntrySrNo, String serviceDate, String serviceDescription, String categoryOfService, double lcyAmtIncVat, double lcyAmtExVat, double lcyVatAmt, int quantity, String trnRefNo, String vatRate, String custNo, long stmtId) {
            this.invType = invType==null?"":invType;
            this.invRecptNo = invRecptNo;
            this.branchName = branchName==null?"":branchName;
            this.acEntrySrNo = acEntrySrNo==null?"":acEntrySrNo;
            this.serviceDate = serviceDate==null?"":serviceDate;
            this.serviceDescription = serviceDescription==null?"":serviceDescription;
            this.categoryOfService = categoryOfService==null?"":categoryOfService;
            this.lcyAmtIncVat = lcyAmtIncVat;
            this.lcyAmtExVat = lcyAmtExVat;
            this.lcyVatAmt = lcyVatAmt;
            this.quantity = quantity;
            this.trnRefNo = trnRefNo==null?"":trnRefNo;;
            this.vatRate = vatRate==null?"":vatRate;;
            this.custNo = custNo==null?"":custNo;;
            this.trnId = trnId;
        }

        public String getInvType() {
            return invType;
        }

        public void setInvType(String invType) {
            this.invType = invType==null?"":invType;
        }

        public int getInvRecptNo() {
            return invRecptNo;
        }

        public void setInvRecptNo(int invRecptNo) {
            this.invRecptNo = invRecptNo;
        }

        public String getBranchName() {
            return branchName;
        }

        public void setBranchName(String branchName) {
            this.branchName = branchName;
        }

        public String getAcEntrySrNo() {
            return acEntrySrNo;
        }

        public void setAcEntrySrNo(String acEntrySrNo) {
            this.acEntrySrNo = acEntrySrNo==null?"":acEntrySrNo;
        }

        public String getServiceDate() {
            return serviceDate;
        }

        public void setServiceDate(String serviceDate) {
            this.serviceDate = serviceDate==null?"":serviceDate;
        }

        public String getServiceDescription() {
            return serviceDescription;
        }

        public void setServiceDescription(String serviceDescription) {
            this.serviceDescription = serviceDescription==null?"":serviceDescription;
        }

        public String getCategoryOfService() {
            return categoryOfService;
        }

        public void setCategoryOfService(String categoryOfService) {
            this.categoryOfService = categoryOfService==null?"":categoryOfService;
        }

        public double getLcyAmtIncVat() {
            return lcyAmtIncVat;
        }

        public void setLcyAmtIncVat(double lcyAmtIncVat) {
            this.lcyAmtIncVat = lcyAmtIncVat;
        }

        public double getLcyAmtExVat() {
            return lcyAmtExVat;
        }

        public void setLcyAmtExVat(double lcyAmtExVat) {
            this.lcyAmtExVat = lcyAmtExVat;
        }

        public double getLcyVatAmt() {
            return lcyVatAmt;
        }

        public void setLcyVatAmt(double lcyVatAmt) {
            this.lcyVatAmt = lcyVatAmt;
        }

        public int getQuantity() {
            return quantity;
        }

        public void setQuantity(int quantity) {
            this.quantity = quantity;
        }

        public String getTrnRefNo() {
            return trnRefNo;
        }

        public void setTrnRefNo(String trnRefNo) {
            this.trnRefNo = trnRefNo==null?"":trnRefNo;
        }

        public String getVatRate() {
            return vatRate;
        }

        public void setVatRate(String vatRate) {
            this.vatRate = vatRate==null?"":vatRate;
        }

        public String getCustNo() {
            return custNo;
        }

        public void setCustNo(String custNo) {
            this.custNo = custNo==null?"":custNo;
        }

        public long getTrnId() {
            return trnId;
        }

        public void setTrnId(long trnId) {
            this.trnId = trnId;
        }
    }
}
