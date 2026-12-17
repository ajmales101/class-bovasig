package UTILS;

import oracle.jdbc.OracleCallableStatement;
import org.w3c.dom.Document;
import org.w3c.dom.NamedNodeMap;
import org.w3c.dom.Node;
import org.w3c.dom.NodeList;
import org.xml.sax.SAXException;

import javax.xml.parsers.DocumentBuilder;
import javax.xml.parsers.DocumentBuilderFactory;
import javax.xml.parsers.ParserConfigurationException;
import javax.xml.xpath.XPathExpression;
import javax.xml.xpath.XPathFactory;
import java.io.*;
import java.nio.ByteBuffer;
import java.nio.channels.FileChannel;
import java.nio.channels.FileLock;
import java.nio.charset.Charset;
import java.sql.*;
import java.text.DateFormat;
import java.text.SimpleDateFormat;
import java.util.Date;
import java.util.*;

//todo STATUS
//todo 1.initiat
//todo 2.in procesare
//todo 3.pachet gata cu succes
//todo 4.start clasa java
//todo 10 finalizat de clasa java sau are vreo eroarea

//modificat 28.09.2021 - pentru CREQ-407 -> am facut fisiere separat in functie de adresa (LOCAL sau FOREIGN)

//modificat 12.03.2024 Doru - pentru CREQ-871 -> am adaugat functia de verificare pe processid (verifyProcessToRun)

//modificat 06.06.2024 Doru - pentru CPRD-9352 -> am schimbat SOF -> SOFF

public class REPORT_UTILS {

    // private static  String JDBCDRIVERUAT ="jdbc:oracle:thin:@10.16.8.33:1521/"; //FCUB1T
    // private static  String JDBCDRIVERDEV ="jdbc:oracle:thin:@10.16.12.35:1521/"; //+ORCL
    // private static  String JDBCDRIVERPROD ="jdbc:oracle:thin:@10.13.7.124:1521/"; //+prod//

    //ia proces de rulat dupa id sau dupa tip
    public static Process getProcessToRun(Connection connection, int pr_type, long pr_id) throws SQLException {

        Process p = null;
        PreparedStatement pstmt;
        ResultSet rs;
        String sql = "";
        if (pr_id == -1) {
            //ia un proces cu pachetul rulat ( La un moment dat poate fi un singur proces care nu e finalizat in tabel)
            //ia un proces cu pachetul rulat ( La un moment dat poate fi un singur proces care nu e finalizat in tabel)
            sql = "SELECT * FROM (SELECT pr_id, " +
                    " pr_type, " +
                    " pr_status, " +
                    " to_char(pr_bank_date,'yyyymmdd') as pr_bank_date, " +
                    " pr_errors, " +
                    " pr_started, " +
                    " pr_ended, " +
                    " pr_date_created, " +
                    " pr_created_by, " +
                    " pr_cont_adhoc, " +
                    " pr_reason, " +
                    " pr_branch, " +
                    " pr_run_type FROM BV_PROCESSES where PR_TYPE=? and PR_STATUS=3 ORDER BY PR_DATE_CREATED) WHERE rownum=1";

        } else {//Daca se da pr_id
            sql = "SELECT pr_id, " +
                    " pr_type, " +
                    " pr_status, " +
                    " to_char(pr_bank_date,'yyyymmdd') as pr_bank_date, " +
                    " pr_errors, " +
                    " pr_started, " +
                    " pr_ended, " +
                    " pr_date_created, " +
                    " pr_created_by, " +
                    " pr_cont_adhoc, " +
                    " pr_reason, " +
                    " pr_branch, " +
                    " pr_run_type FROM BV_PROCESSES where PR_ID=?";
        }
        try (PreparedStatement ps = connection.prepareStatement(sql)) {
            if (pr_id == -1) {
                ps.setInt(1, pr_type);
            } else {
                ps.setLong(1, pr_id);
            }
            try (ResultSet r = ps.executeQuery()) {
                if (!r.next()) {
                    return null;
                }
                p = new Process(r.getLong("PR_ID"), r.getString("PR_BANK_DATE"), r.getString("PR_STATUS"), r.getString("PR_TYPE"), r.getInt("PR_ERRORS"),
                        r.getString("PR_STARTED"), r.getString("PR_ENDED"), r.getString("PR_BRANCH"), r.getString("PR_CONT_ADHOC"), r.getString("PR_REASON"), r.getString("PR_RUN_TYPE"));
                return p;
            }
        }
    }


    public static Process verifyProcessToRun(Connection connection, int pr_type, long pr_id) throws SQLException { //CREQ-871 Doru

        Process p = null;
        String sql = "SELECT pr_id, " +
                    " pr_type, " +
                    " pr_status, " +
                    " to_char(pr_bank_date,'yyyymmdd') as pr_bank_date, " +
                    " pr_errors, " +
                    " pr_started, " +
                    " pr_ended, " +
                    " pr_date_created, " +
                    " pr_created_by, " +
                    " pr_cont_adhoc, " +
                    " pr_reason, " +
                    " pr_branch, " +
                    " pr_run_type FROM BV_PROCESSES where PR_ID=?";

        try (PreparedStatement ps = connection.prepareStatement(sql)) {
            ps.setLong(1, pr_id);
            try (ResultSet r = ps.executeQuery()) {
                if (!r.next()) {
                    return null;
                }
                p = new Process(r.getLong("PR_ID"), r.getString("PR_BANK_DATE"), r.getString("PR_STATUS"), r.getString("PR_TYPE"), r.getInt("PR_ERRORS"),
                        r.getString("PR_STARTED"), r.getString("PR_ENDED"), r.getString("PR_BRANCH"), r.getString("PR_CONT_ADHOC"), r.getString("PR_REASON"), r.getString("PR_RUN_TYPE"));
                return p;
            }
        }
    }


    //todo functie care marhceaza procesul finalizat
    public static void updateProcessStatus(long pidproces, int status, int erroare, String mesajEroare, Connection connection) {
        try {//eroare 0 sau 1
            PreparedStatement pstmt = connection.prepareStatement("update BV_PROCESSES set PR_STATUS=?,PR_ERRORS=nvl(PR_ERRORS,0)+?,PR_ENDED=(case when ?=10 then sysdate else null end ) where PR_ID=?");
            pstmt.setInt(1, status);
            pstmt.setInt(2, erroare);
            pstmt.setInt(3, status);
            pstmt.setLong(4, pidproces);
            pstmt.executeUpdate();
            pstmt.close();
            //todo insert in tabelul de erori
            if (erroare == 1 && mesajEroare != null) {
                pstmt = connection.prepareStatement("insert into bv_run_log(lg_id, \n" +
                        "lg_proces, \n" +
                        "lg_type, \n" +
                        "lg_program, \n" +
                        "lg_bank_date, \n" +
                        "lg_desc, \n" +
                        "lg_date_created, \n" +
                        "lg_created_by, \n" +
                        "lg_run_type, \n" +
                        "lg_cont)\n" +
                        "select bv_run_log_sq.nextval,\n" +
                        "pr_id,\n" +
                        "2,\n" +
                        "'ptype='||pr_type,\n" +
                        "pr_bank_date,\n" +
                        "?,\n" +
                        "sysdate,\n" +
                        "pr_created_by,\n" +
                        "pr_run_type,\n" +
                        "pr_cont_adhoc\n" +
                        "from bv_processes\n" +
                        "where pr_id=?");
                //"INSERT INTO BV_ERRORS(ID,ID_PROCES,DETAILS,ERRDATE) VALUES(BV_ERRORS_SQ.NEXTVAL,?,?,sysdate)");
                pstmt.setString(1, mesajEroare);
                pstmt.setLong(2, pidproces);

                pstmt.executeUpdate();
                pstmt.close();
            }
            connection.commit();//todo important commit
        } catch (SQLException e) {
            e.printStackTrace();
            try {
                connection.rollback();
            } catch (SQLException e1) {
                e1.printStackTrace();
            }
        }
    }

    private static volatile String configuredXmlSchemaName = null;
    private static volatile String configuredXmlBovsecuritySchemaName = null;

    //todo citeste initaplicbovasig.xml
    public static Properties parseInitXml(String name) throws IOException, SAXException {

        Properties properties = new Properties();
        Document doc;
        try {
            DocumentBuilderFactory factory = DocumentBuilderFactory.newInstance();
            DocumentBuilder builder = factory.newDocumentBuilder();
            doc = builder.parse(new File(name));
        } catch (ParserConfigurationException e) {
            throw new IOException("Failed to configure XML parser", e);
        }
        NodeList root = doc.getChildNodes();

        Node connectionNode = getNode("connection", root);
        Node databaseNode = getNode("database", connectionNode.getChildNodes());
        Node systemtypeNode = getNode("system-type", connectionNode.getChildNodes());
        Node bovasigdataNode = getNode("bovasig-data", connectionNode.getChildNodes());
        NodeList nodes = bovasigdataNode.getChildNodes();

        String uName = getNodeValue("username", nodes);
        String uPass = getNodeValue("password", nodes);
        String uip = getNodeValue("ip", nodes);
        String uport = getNodeValue("port", nodes);
        String systemType = getNodeValue(systemtypeNode);
        String database = getNodeValue(databaseNode);

        properties.put("username", uName);
        properties.put("password", uPass);
        properties.put("systemtype", systemType);
        properties.put("database", database);
        properties.put("ip", uip);
        properties.put("port", uport);

        String xmlSchema = getNodeValue("fcubs-schema", nodes);
        if (xmlSchema == null || xmlSchema.trim().isEmpty()) {
            xmlSchema = getNodeValue("fcubs-schema", connectionNode.getChildNodes());
        }
        if (xmlSchema != null && !xmlSchema.trim().isEmpty()) {
            properties.put("fcubsSchema", xmlSchema.trim());
            configuredXmlSchemaName = xmlSchema.trim();
        }

        String xmlBovsecuritySchema = getNodeValue("bovsecurity-schema", nodes);
        if (xmlBovsecuritySchema == null || xmlBovsecuritySchema.trim().isEmpty()) {
            xmlBovsecuritySchema = getNodeValue("bovsecurity-schema", connectionNode.getChildNodes());
        }
        if (xmlBovsecuritySchema != null && !xmlBovsecuritySchema.trim().isEmpty()) {
            properties.put("bovsecuritySchema", xmlBovsecuritySchema.trim());
            configuredXmlBovsecuritySchemaName = xmlBovsecuritySchema.trim();
        }

        return properties;
    }

    //todo functie pentru conexiune la baza de date
    public static Connection getDatabaseConnection(String database, String uName, String uPass, String IP, String PORT) throws SQLException {//Arunca exceptie

        Connection connection = null;
        /* password change 12/19/2022*/
        uPass = Decryption(uPass);
        /* password change 12/19/2022*/
        connection = DriverManager.getConnection("jdbc:oracle:thin:@" + IP + ":" + PORT + "/" + database, uName, uPass);
        if (connection != null) {
            connection.setAutoCommit(false);//auto commit false
        }
        return connection;
    }

    protected static Node getNode(String tagName, NodeList nodes) {
        for (int x = 0; x < nodes.getLength(); x++) {
            Node node = nodes.item(x);
            if (node.getNodeName().equalsIgnoreCase(tagName)) {
                return node;
            }
        }
        return null;
    }

    private static String getNodeValue(Node node) {
        NodeList childNodes = node.getChildNodes();
        for (int x = 0; x < childNodes.getLength(); x++) {
            Node data = childNodes.item(x);
            if (data.getNodeType() == Node.TEXT_NODE)
                return data.getNodeValue();
        }
        return "";
    }

    private static String getNodeValue(String tagName, NodeList nodes) {
        for (int x = 0; x < nodes.getLength(); x++) {
            Node node = nodes.item(x);
            if (node.getNodeName().equalsIgnoreCase(tagName)) {
                NodeList childNodes = node.getChildNodes();
                for (int y = 0; y < childNodes.getLength(); y++) {
                    Node data = childNodes.item(y);
                    if (data.getNodeType() == Node.TEXT_NODE)
                        return data.getNodeValue();
                }
            }
        }
        return "";
    }

    public static String formatdata() {
        Date currentDate = new Date();
        long oracurenta = currentDate.getTime();//System.out.println("orafis="+orafis);
        DateFormat df = new SimpleDateFormat("dd/MM/yyyy hh:mm:ss");
        String datacurenta = df.format(currentDate);
        return datacurenta;
    }

    //todo get writable error
    public static String getCustomStackTrace(Throwable throwable) {
        StringBuilder result = new StringBuilder("Error: ");
        result.append(throwable.toString());
        String NL = "\r\n";

        for (StackTraceElement element : throwable.getStackTrace()) {
            result.append(element);
            result.append(NL);
        }
        return result.toString();
    }

    //todo functie care face cleanup
    public static void cleanup(Connection con, Statement s, ResultSet r, OracleCallableStatement pstmt) {
        if (r != null) {
            try { r.close(); } catch (Exception ignored) {}
        }
        if (pstmt != null) {
            try { pstmt.close(); } catch (Exception ignored) {}
        }
        if (s != null) {
            try { s.close(); } catch (Exception ignored) {}
        }
        if (con != null) {
            try { con.close(); } catch (Exception ignored) {}
        }
    }

    public static void golesteDirector(String pathDirector, String dontDelete) throws Exception {
        File dir = new File(pathDirector);
        File[] files = dir.listFiles();
        if (files == null) {
            return;
        }
        for (File file : files) {
            if (!file.isDirectory() && !file.getName().equals(dontDelete))//CORONA_FILES.LOG
                file.delete();
        }
    }

    public static String currentDateFileName() {
        Date currentDate = new Date();
        long oracurenta = currentDate.getTime();
        DateFormat df = new SimpleDateFormat("ddMMyyyy");
        String datacurenta = df.format(oracurenta);
        return datacurenta;
    }

    public static String currentDate() {
        Date currentDate = new Date();
        long oracurenta = currentDate.getTime();
        DateFormat df = new SimpleDateFormat("yyyy-MM-dd'T'HH:mm:ss'Z'");
        String datacurenta = df.format(oracurenta);
        return datacurenta;
    }

    static public String currentDateLogName() {
        Date currentDate = new Date();
        long oracurenta = currentDate.getTime();
        DateFormat df = new SimpleDateFormat("ddMMyyyy'-'HHmmss");
        String datacurenta = df.format(oracurenta);
        return datacurenta;
    }

    public static String codData() {
        Date currentDate = new Date();
        long oracurenta = currentDate.getTime();
        DateFormat df = new SimpleDateFormat("yyyyMMdd");
        String datacurenta = df.format(oracurenta);
        return datacurenta;
    }

    public static void create_folder(String path) {
        File f = new File(path);
        if (!f.exists()) {
            f.mkdir();
        }
    }

    /**
     * Resolves the BOVSECURITY schema name dynamically using the following priority:
     *   1. JVM system property: -Dbovasig.bovsecurity.schema=...
     *   2. Environment variable: BOVASIG_BOVSECURITY_SCHEMA
     *   3. Optional &lt;bovsecurity-schema&gt; element in initaplicbovasig_*.xml
     *   4. BV_PARAMETRII row (PR_NUME = 'BOVSECURITY_SCHEMA', PR_VALOARE1_EN)
     *   5. Default fallback when not configured anywhere: "BOVASIG"
     */
    public static String getBovsecuritySchemaName(Connection connection) throws Exception {
        String candidate = firstNonBlank(
                System.getProperty("bovasig.bovsecurity.schema"),
                System.getenv("BOVASIG_BOVSECURITY_SCHEMA"),
                configuredXmlBovsecuritySchemaName
        );
        if (candidate != null) {
            return validateSchemaIdentifier(candidate);
        }

        if (connection != null) {
            try (Statement stmt = connection.createStatement();
                 ResultSet rs = stmt.executeQuery(
                         "select pr_valoare1_en from bv_parametrii where pr_nume='BOVSECURITY_SCHEMA'")) {
                if (rs.next()) {
                    candidate = firstNonBlank(rs.getString(1));
                }
            } catch (SQLException ignored) {
                // Fall through to safe default when BV_PARAMETRII does not have the entry
            }
            if (candidate != null) {
                return validateSchemaIdentifier(candidate);
            }
        }

        return "BOVASIG";
    }

    private static String resolveBovsecuritySchemaOrDefault(Connection connection) {
        try {
            return getBovsecuritySchemaName(connection);
        } catch (Exception ignored) {
            return "BOVASIG";
        }
    }

    /**
     * Resolves the Core Banking (FCUBS) schema name dynamically using the following priority:
     *   1. JVM system property: -Dbovasig.fcubs.schema=...
     *   2. Environment variable: BOVASIG_FCUBS_SCHEMA
     *   3. Optional &lt;fcubs-schema&gt; element in initaplicbovasig_*.xml
     *   4. BV_PARAMETRII row (PR_NUME = 'FCUBS_SCHEMA', PR_VALOARE1_EN)
     *   5. Legacy &lt;bovsecuritySchema&gt;.bv_system_parameters (TYPE = 'FCUBE')
     *   6. Default fallback when not configured anywhere: "FCUBS"
     */
    public static String getSchemaName(Connection connection) throws Exception {
        String candidate = firstNonBlank(
                System.getProperty("bovasig.fcubs.schema"),
                System.getenv("BOVASIG_FCUBS_SCHEMA"),
                configuredXmlSchemaName
        );
        if (candidate != null) {
            return validateSchemaIdentifier(candidate);
        }

        if (connection != null) {
            // 4. Check BV_PARAMETRII (manageable via BOVASIG UI Parameters screen)
            try (Statement stmt = connection.createStatement();
                 ResultSet rs = stmt.executeQuery(
                         "select pr_valoare1_en from bv_parametrii where pr_nume='FCUBS_SCHEMA'")) {
                if (rs.next()) {
                    candidate = firstNonBlank(rs.getString(1));
                }
            } catch (SQLException ignored) {
                // Fall through to legacy table
            }
            if (candidate != null) {
                return validateSchemaIdentifier(candidate);
            }

            // 5. Legacy <bovsecuritySchema>.bv_system_parameters (existing PROD/GSIT setups)
            String bovsecuritySchema = resolveBovsecuritySchemaOrDefault(connection);
            try (Statement stmt = connection.createStatement();
                 ResultSet rs = stmt.executeQuery(
                         "select schema_name from " + bovsecuritySchema + ".bv_system_parameters where type='FCUBE'")) {
                while (rs.next()) {
                    candidate = firstNonBlank(rs.getString(1));
                }
            } catch (SQLException ignored) {
                // Fall through to safe default when bv_system_parameters is not present (e.g., local DB)
            }
            if (candidate != null) {
                return validateSchemaIdentifier(candidate);
            }
        }

        return "FCUBS";
    }

    private static String firstNonBlank(String... values) {
        for (String v : values) {
            if (v != null && !v.trim().isEmpty()) {
                return v.trim();
            }
        }
        return null;
    }

    private static String validateSchemaIdentifier(String schema) throws Exception {
        if (!schema.matches("^[A-Za-z][A-Za-z0-9_$#]{0,127}$")) {
            throw new Exception("Invalid Oracle schema identifier configured: " + schema);
        }
        return schema;
    }

    //todo preia adresa unei banci
    public static LinkedHashMap<String, String> getAdresaBanca(Connection connection) throws Exception {
        LinkedHashMap<String, String> adresa = new LinkedHashMap<>();//pastreaza ordinea
        try (Statement stmt = connection.createStatement();
             ResultSet rs = stmt.executeQuery("select pr_valoare1_EN, pr_valoare2_EN from bv_parametrii where pr_nume='BANK_ADDRESS' order by pr_id")) {
            while (rs.next()) {
                adresa.put(rs.getString(2), rs.getString(1));
            }
        }
        return adresa;
    }

    //todo se ruleaza doar pentru procesele EOD
    public static ArrayList<Process> getProcessesToRunEOD(Connection connection) throws SQLException {
        ArrayList<Process> proceseDeRulat = new ArrayList<>();
        //poate sa fie maxim 1 proces de un tip cu status 3
        String sql = "SELECT pr_id, " +
                " pr_type, " +
                " pr_status, " +
                " to_char(pr_bank_date,'yyyymmdd') as pr_bank_date, " +
                " pr_errors, " +
                " pr_started, " +
                " pr_ended, " +
                " pr_date_created, " +
                " pr_created_by, " +
                " pr_cont_adhoc, " +
                " pr_reason, " +
                " pr_branch, " +
                " pr_run_type FROM BV_PROCESSES where PR_STATUS=3 and PR_REASON='EOD' and exists " + //ia procese doar daca s-a terminat is_eod
                " (select rl.lg_bank_date from bv_run_log rl inner join bv_sttm_dates d on rl.lg_bank_date=d.prev_working_day and rl.lg_desc='End' and rl.lg_program='is_eod') ORDER BY PR_DATE_CREATED";//todo 3=pachet executat
        try (PreparedStatement pstmt = connection.prepareStatement(sql);
             ResultSet rs = pstmt.executeQuery()) {
            while (rs.next()) {
                Process p = new Process(rs.getLong("PR_ID"), rs.getString("PR_BANK_DATE"), rs.getString("PR_STATUS"), rs.getString("PR_TYPE"), rs.getInt("PR_ERRORS"),
                        rs.getString("PR_STARTED"), rs.getString("PR_ENDED"), rs.getString("PR_BRANCH"), rs.getString("PR_CONT_ADHOC"), rs.getString("PR_REASON"), rs.getString("PR_RUN_TYPE"));
                proceseDeRulat.add(p);
            }
        }
        return proceseDeRulat;
    }

    public static String getPrevBankDate(Connection conn, String schema_name) throws SQLException {
        String bank_date = "";
        String effectiveFcubs = (schema_name != null && !schema_name.trim().isEmpty()) ? schema_name.trim() : "FCUBS";
        String bovsecuritySchema = resolveBovsecuritySchemaOrDefault(conn);
        String sqlBankDate = "select to_char(d.prev_working_day,'yyyymmdd') as bank_date from " + effectiveFcubs + ".sttm_dates d inner join " + bovsecuritySchema + ".bv_system_parameters s on d.branch_code=s.ho_branch_code ";

        try (Statement stmt = conn.createStatement();
             ResultSet rs = stmt.executeQuery(sqlBankDate)) {
            while (rs.next()) {
                bank_date = rs.getString(1);
            }
        }
        return bank_date;
    }

    public static String replaceCharacter(String source) {

        if (source == null) source = "";
        source = source.replaceAll("&", "&amp;");
        source = source.replaceAll("<", "&lt;");
        source = source.replaceAll(">", "&gt;");
        source = source.replaceAll("'", "&apos;");
        source = source.replaceAll("\"", "&quot;");

        return source;
    }
    //todo functie verifica daca e in procesare deja (nu mai are rost, se verifica la inserare si in pachet asta)
    //todo clasele doar scriu in fisiere
    /*public static boolean alreadyProcessing(Connection connection,int pr_type) throws SQLException{
        PreparedStatement pstmt;
        ResultSet rs;
        pstmt=connection.prepareStatement("SELECT PR_ID FROM BV_PROCESSES where PR_TYPE=? and PR_STATUS=2");
        pstmt.setInt(1,pr_type);
        rs=pstmt.executeQuery();
        if(!rs.next()){
            pstmt.close();
            rs.close();
            return false;
        }
        else{
            pstmt.close();
            rs.close();
            return true;
        }
    }*/

    //todo functie care insereaza process
   /* public static long insertProces(Connection connection,int pr_type,String pdata,String user,String preason,String pruntype,String pbranch,String pcontadhoc) throws Exception {

        //todo la eod inainte procesele sunt inserate, si dupaia claselor se da id-ul procesului
        OracleCallableStatement pstmt;
        long id=0;
        String querry = "begin ? := actualizari.add_manual_process(?,?,?,?,?,?,?,?,?,?); end;";
        pstmt= (OracleCallableStatement) connection.prepareCall(querry);
        pstmt.registerOutParameter(1, OracleTypes.VARCHAR);
        pstmt.registerOutParameter(2, OracleTypes.NUMBER);

        pstmt.setNUMBER(2,null);//null==process nou, nr=update process
        pstmt.setNUMBER(3,new NUMBER(pr_type));//ptype
        pstmt.setString(4,pdata);//data pt care sa ruleze procesul
        pstmt.setString(5,user);
        pstmt.setString(6,preason);
        pstmt.setString(7,"EN");
        pstmt.setString(8,pbranch);
        pstmt.setString(9,pruntype);//run type
        pstmt.setString(10,pcontadhoc);//cont adhod
        pstmt.setString(11,"new");
        pstmt.executeUpdate();
        String peroare = pstmt.getString(1);
        if (peroare != null && peroare.compareTo("OK") != 0) {
            connection.rollback();
            pstmt.close();
            throw new Exception(peroare);
        }
        else{
            id = pstmt.getNUMBER(2).longValue();
            pstmt.close();
            connection.commit();
            return  id;

        }
    }*/

    public static ByteBuffer str_to_bb(String msg, Charset charset) {
        return ByteBuffer.wrap(msg.getBytes(charset));
    }

    //functie care creaza fisiere care contin 2000 de extrase each
    //modificat 28.09.2021 - pentru CREQ-407 -> am facut fisiere separat in functie de adresa (LOCAL sau FOREIGN)
    //functie care creaza fisiere care contin 2000 de extrase each
    public static void packageFiles(String tipStatement, String path, String runType) {
        System.out.println("FILE PACK FOR " + tipStatement + " HAS STARTED!");
        //daca trebuie optimizat use bufferedwriter
        File dir = new File(path);
        Date date = new Date();
        String data = "";

        //File lock
        RandomAccessFile rafCasaLocal = null;
        RandomAccessFile rafCasaForeign = null;
        RandomAccessFile rafTermLocal = null;
        RandomAccessFile rafTermForeign = null;
        RandomAccessFile rafOtherLocal = null;
        RandomAccessFile rafOtherForeign = null;

        FileChannel fcCasaLocal = null;
        FileChannel fcCasaForeign = null;
        FileChannel fcTermLocal = null;
        FileChannel fcTermForeign = null;
        FileChannel fcOtherLocal = null;
        FileChannel fcOtherForeign = null;

        FileLock flCasaLocal = null;
        FileLock flCasaForeign = null;
        FileLock flTermLocal = null;
        FileLock flTermForeign = null;
        FileLock flOtherLocal = null;
        FileLock flOtherForeign = null;

        File outputFileCasaLocale = null;
        File outputFileCasaForeign = null;
        File outputFileTermLocal = null;
        File outputFileTermForeign = null;
        File outputFileOtherLocal = null;
        File outputFileOtherForeign = null;

        //nr statements scrise, la 2000 create new file
        int nrStatementsCasaLocal = 0;
        int nrStatementsCasaForeign = 0;
        int nrStatementsTermLocal = 0;
        int nrStatementsTermForeign = 0;
        int nrStatementsOtherLocal = 0;
        int nrStatementsOtherForeign = 0;

        //nr fisiere de batch create
        int nrFisiereCasaLocal = 0;
        int nrFisiereCasaForeign = 0;
        int nrFisiereTermLocal = 0;
        int nrFisiereTermForeign = 0;
        int nrFisiereOtherLocal = 0;
        int nrFisiereOtherForeign = 0;


        //Get Subfoldere din director mama
        ArrayList<String> pathSubfoldere = new ArrayList<>();
        if (dir != null) {
            //Toate subfolderele din folderul mama
            pathSubfoldere = parcurgereFoldere(dir);
        } else {
            System.out.println("Couldn`t package +" + tipStatement + " files!");
            return;
        }

        // Pre-scan all subfolders to calculate exact total files for concatenation progress
        java.util.LinkedHashMap<String, ArrayList<String>> filesBySubfolder = new java.util.LinkedHashMap<>();
        int totalFilesToConcat = 0;
        for (String subfolder : pathSubfoldere) {
            ArrayList<String> subFiles = new ArrayList<>();
            File sdirScan = new File(subfolder);
            parcurgereFisiereXml(".*\\.xml", sdirScan, subFiles);
            filesBySubfolder.put(subfolder, subFiles);
            totalFilesToConcat += subFiles.size();
        }
        int totalCompletedConcat = 0;
        ProgressReporter.concatenationPhaseStart("ALL", totalFilesToConcat, -1, path);

        for (String subfolder : pathSubfoldere) {

            System.out.println("Path Folder:" + subfolder);
            ArrayList<String> pathfisieree = filesBySubfolder.getOrDefault(subfolder, new ArrayList<>());
            File sdir = new File(subfolder);
            String subdirName = sdir.getName();

            data = new SimpleDateFormat("yyyyMMddHHmmss").format(date);

            nrStatementsCasaLocal = 0;
            nrStatementsCasaForeign = 0;
            nrStatementsTermLocal = 0;
            nrStatementsTermForeign = 0;
            nrStatementsOtherLocal = 0;
            nrStatementsOtherForeign = 0;
            int batchFilesCasaLocal = 0;
            int batchFilesCasaForeign = 0;
            int batchFilesTermLocal = 0;
            int batchFilesTermForeign = 0;
            int batchFilesOtherLocal = 0;
            int batchFilesOtherForeign = 0;


            rafCasaLocal = null;
            rafCasaForeign = null;
            rafTermLocal = null;
            rafTermForeign = null;
            rafOtherLocal = null;
            rafOtherForeign = null;

            fcCasaLocal = null;
            fcCasaForeign = null;
            fcTermLocal = null;
            fcTermForeign = null;
            fcOtherLocal = null;
            fcOtherForeign = null;

            flCasaLocal = null;
            flCasaForeign = null;
            flTermLocal = null;
            flTermForeign = null;
            flOtherLocal = null;
            flOtherForeign = null;

            //parcurge fisierele xml
            for (String pathfisier : pathfisieree) {
                File f = new File(pathfisier);
                String localeFisier = "";
                if (tipStatement.equals("XMLBOV")) {//caz special
                    try {
                        if (f.getName().toUpperCase().contains("CASA")) {
                            localeFisier = getStmtCountry(f, "CASA");
                            if (localeFisier.equals("LOCAL")) {
                                if (nrStatementsCasaLocal % 2000 == 0 || nrStatementsCasaLocal == 0) {
                                    //Create new file
                                    nrFisiereCasaLocal++;
                                    if (rafCasaLocal != null) {
                                        fcCasaLocal.write(str_to_bb("</Statements>", Charset.defaultCharset()));
                                        if (!(flCasaLocal == null)) {
                                            flCasaLocal.release();//unlock file
                                        }
                                        if (!(rafCasaLocal == null)) {
                                            rafCasaLocal.close();
                                        }
                                        if (!(fcCasaLocal == null)) {
                                            fcCasaLocal.close();
                                        }
                                        if (outputFileCasaLocale != null) {
                                            ProgressReporter.concatenationBatchDone(outputFileCasaLocale.getName(), subdirName, "LOCAL", "casa_batch",
                                                    batchFilesCasaLocal, outputFileCasaLocale.exists() ? outputFileCasaLocale.length() : -1L,
                                                    totalCompletedConcat, totalFilesToConcat);
                                        }
                                        batchFilesCasaLocal = 0;
                                    }
                                    outputFileCasaLocale = new File(subfolder + "/", "CASA_" + runType + "_LOCAL_" + data + "_FILE" + nrFisiereCasaLocal + ".xml");
                                    ProgressReporter.concatenationBatchStart(outputFileCasaLocale.getName(), subdirName, "LOCAL", "casa_batch",
                                            -1, nrFisiereCasaLocal, -1, totalCompletedConcat, totalFilesToConcat);
                                    rafCasaLocal = new RandomAccessFile(outputFileCasaLocale, "rw");
                                    fcCasaLocal = rafCasaLocal.getChannel();
                                    flCasaLocal = fcCasaLocal.tryLock();//lock file
                                    fcCasaLocal.write(str_to_bb("<?xml version=\"1.0\" encoding=\"UTF-8\" standalone=\"no\"?>\n", Charset.defaultCharset()));
                                    fcCasaLocal.write(str_to_bb("<Statements>\n", Charset.defaultCharset()));
                                    System.out.println(subfolder + "/" + "CASA_" + runType + "_LOCAL_" + data + "_FILE" + nrFisiereCasaLocal + ".xml");
                                }
                                //Append to new file, introduce statement in fisierul mare
                                if (fcCasaLocal != null) {
                                    ProgressReporter.concatenationFileStart(f.getName(), outputFileCasaLocale.getName(), subdirName, "LOCAL", totalCompletedConcat, totalFilesToConcat);
                                    FileReader fr = new FileReader(f.getAbsolutePath());
                                    BufferedReader br = new BufferedReader(fr);
                                    String s;
                                    while ((s = br.readLine()) != null) {
                                        if (s.contains("<?") || s.contains("</Statements>") || s.contains("<Statements>")) {
                                            continue;
                                        }
                                        fcCasaLocal.write(str_to_bb(s + "\n", Charset.defaultCharset())); // write to output file
                                    }
                                    fr.close();
                                    br.close();
                                    nrStatementsCasaLocal++;
                                    batchFilesCasaLocal++;
                                    totalCompletedConcat++;
                                    ProgressReporter.concatenationFileDone(f.getName(), outputFileCasaLocale.getName(), subdirName, "LOCAL", f.length(), totalCompletedConcat, totalFilesToConcat);
                                }
                            }

                            if (localeFisier.equals("FOREIGN")) {
                                if (nrStatementsCasaForeign % 2000 == 0 || nrStatementsCasaForeign == 0) {
                                    //Create new file
                                    nrFisiereCasaForeign++;
                                    if (rafCasaForeign != null) {
                                        fcCasaForeign.write(str_to_bb("</Statements>", Charset.defaultCharset()));
                                        if (!(flCasaForeign == null)) {
                                            flCasaForeign.release();//unlock file
                                        }
                                        if (!(rafCasaForeign == null)) {
                                            rafCasaForeign.close();
                                        }
                                        if (!(fcCasaForeign == null)) {
                                            fcCasaForeign.close();
                                        }
                                        if (outputFileCasaForeign != null) {
                                            ProgressReporter.concatenationBatchDone(outputFileCasaForeign.getName(), subdirName, "FOREIGN", "casa_batch",
                                                    batchFilesCasaForeign, outputFileCasaForeign.exists() ? outputFileCasaForeign.length() : -1L,
                                                    totalCompletedConcat, totalFilesToConcat);
                                        }
                                        batchFilesCasaForeign = 0;
                                    }
                                    outputFileCasaForeign = new File(subfolder + "/", "CASA_" + runType + "_FOREIGN_" + data + "_FILE" + nrFisiereCasaForeign + ".xml");
                                    ProgressReporter.concatenationBatchStart(outputFileCasaForeign.getName(), subdirName, "FOREIGN", "casa_batch",
                                            -1, nrFisiereCasaForeign, -1, totalCompletedConcat, totalFilesToConcat);
                                    rafCasaForeign = new RandomAccessFile(outputFileCasaForeign, "rw");
                                    fcCasaForeign = rafCasaForeign.getChannel();
                                    flCasaForeign = fcCasaForeign.tryLock();//lock file
                                    fcCasaForeign.write(str_to_bb("<?xml version=\"1.0\" encoding=\"UTF-8\" standalone=\"no\"?>\n", Charset.defaultCharset()));
                                    fcCasaForeign.write(str_to_bb("<Statements>\n", Charset.defaultCharset()));
                                    System.out.println(subfolder + "/" + "CASA_" + runType + "_FOREIGN_" + data + "_FILE" + nrFisiereCasaForeign + ".xml");
                                }
                                //Append to new file, introduce statement in fisierul mare
                                if (fcCasaForeign != null) {
                                    ProgressReporter.concatenationFileStart(f.getName(), outputFileCasaForeign.getName(), subdirName, "FOREIGN", totalCompletedConcat, totalFilesToConcat);
                                    FileReader fr = new FileReader(f.getAbsolutePath());
                                    BufferedReader br = new BufferedReader(fr);
                                    String s;
                                    while ((s = br.readLine()) != null) {
                                        if (s.contains("<?") || s.contains("</Statements>") || s.contains("<Statements>")) {
                                            continue;
                                        }
                                        fcCasaForeign.write(str_to_bb(s + "\n", Charset.defaultCharset())); // write to output file
                                    }
                                    fr.close();
                                    br.close();
                                    nrStatementsCasaForeign++;
                                    batchFilesCasaForeign++;
                                    totalCompletedConcat++;
                                    ProgressReporter.concatenationFileDone(f.getName(), outputFileCasaForeign.getName(), subdirName, "FOREIGN", f.length(), totalCompletedConcat, totalFilesToConcat);
                                }
                            }
                        } else if (f.getName().toUpperCase().contains("TERM")) {
                            localeFisier = getStmtCountry(f, "TERM");
                            if (localeFisier.equals("LOCAL")) {
                                if (nrStatementsTermLocal % 2000 == 0 || nrStatementsTermLocal == 0) {
                                    //Create new file
                                    nrFisiereTermLocal++;
                                    if (rafTermLocal != null) {
                                        fcTermLocal.write(str_to_bb("</Statements>", Charset.defaultCharset()));
                                        if (!(flTermLocal == null)) {
                                            flTermLocal.release();//unlock file
                                        }
                                        if (!(rafTermLocal == null)) {
                                            rafTermLocal.close();
                                        }
                                        if (!(fcTermLocal == null)) {
                                            fcTermLocal.close();
                                        }
                                        if (outputFileTermLocal != null) {
                                            ProgressReporter.concatenationBatchDone(outputFileTermLocal.getName(), subdirName, "LOCAL", "term_batch",
                                                    batchFilesTermLocal, outputFileTermLocal.exists() ? outputFileTermLocal.length() : -1L,
                                                    totalCompletedConcat, totalFilesToConcat);
                                        }
                                        batchFilesTermLocal = 0;
                                    }
                                    outputFileTermLocal = new File(subfolder + "/", "TERM_" + runType + "_LOCAL_" + data + "_FILE" + nrFisiereTermLocal + ".xml");
                                    ProgressReporter.concatenationBatchStart(outputFileTermLocal.getName(), subdirName, "LOCAL", "term_batch",
                                            -1, nrFisiereTermLocal, -1, totalCompletedConcat, totalFilesToConcat);
                                    rafTermLocal = new RandomAccessFile(outputFileTermLocal, "rw");
                                    fcTermLocal = rafTermLocal.getChannel();
                                    flTermLocal = fcTermLocal.tryLock();//lock file
                                    fcTermLocal.write(str_to_bb("<?xml version=\"1.0\" encoding=\"UTF-8\" standalone=\"no\"?>\n", Charset.defaultCharset()));
                                    fcTermLocal.write(str_to_bb("<Statements>\n", Charset.defaultCharset()));

                                    System.out.println(subfolder + "/" + "TERM_" + runType + "_LOCAL_" + data + "_FILE" + nrFisiereTermLocal + ".xml");
                                }
                                //Append to new file
                                if (fcTermLocal != null) {
                                    ProgressReporter.concatenationFileStart(f.getName(), outputFileTermLocal.getName(), subdirName, "LOCAL", totalCompletedConcat, totalFilesToConcat);
                                    FileReader fr = new FileReader(f.getAbsolutePath());
                                    BufferedReader br = new BufferedReader(fr);
                                    String s;
                                    while ((s = br.readLine()) != null) {
                                        if (s.contains("<?") || s.contains("</Statements>") || s.contains("<Statements>")) {
                                            continue;
                                        }
                                        fcTermLocal.write(str_to_bb(s + "\n", Charset.defaultCharset())); // write to output file
                                    }
                                    fr.close();
                                    br.close();
                                    nrStatementsTermLocal++;
                                    batchFilesTermLocal++;
                                    totalCompletedConcat++;
                                    ProgressReporter.concatenationFileDone(f.getName(), outputFileTermLocal.getName(), subdirName, "LOCAL", f.length(), totalCompletedConcat, totalFilesToConcat);
                                }
                            }

                            if (localeFisier.equals("FOREIGN")) {
                                if (nrStatementsTermForeign % 2000 == 0 || nrStatementsTermForeign == 0) {
                                    //Create new file
                                    nrFisiereTermForeign++;
                                    if (rafTermForeign != null) {
                                        fcTermForeign.write(str_to_bb("</Statements>", Charset.defaultCharset()));
                                        if (!(flTermForeign == null)) {
                                            flTermForeign.release();//unlock file
                                        }
                                        if (!(rafTermForeign == null)) {
                                            rafTermForeign.close();
                                        }
                                        if (!(fcTermForeign == null)) {
                                            fcTermForeign.close();
                                        }
                                        if (outputFileTermForeign != null) {
                                            ProgressReporter.concatenationBatchDone(outputFileTermForeign.getName(), subdirName, "FOREIGN", "term_batch",
                                                    batchFilesTermForeign, outputFileTermForeign.exists() ? outputFileTermForeign.length() : -1L,
                                                    totalCompletedConcat, totalFilesToConcat);
                                        }
                                        batchFilesTermForeign = 0;
                                    }
                                    outputFileTermForeign = new File(subfolder + "/", "TERM_" + runType + "_FOREIGN_" + data + "_FILE" + nrFisiereTermForeign + ".xml");
                                    ProgressReporter.concatenationBatchStart(outputFileTermForeign.getName(), subdirName, "FOREIGN", "term_batch",
                                            -1, nrFisiereTermForeign, -1, totalCompletedConcat, totalFilesToConcat);
                                    rafTermForeign = new RandomAccessFile(outputFileTermForeign, "rw");
                                    fcTermForeign = rafTermForeign.getChannel();
                                    flTermForeign = fcTermForeign.tryLock();//lock file
                                    fcTermForeign.write(str_to_bb("<?xml version=\"1.0\" encoding=\"UTF-8\" standalone=\"no\"?>\n", Charset.defaultCharset()));
                                    fcTermForeign.write(str_to_bb("<Statements>\n", Charset.defaultCharset()));

                                    System.out.println(subfolder + "/" + "TERM_" + runType + "_FOREIGN_" + data + "_FILE" + nrFisiereTermForeign + ".xml");
                                }
                                //Append to new file
                                if (fcTermForeign != null) {
                                    ProgressReporter.concatenationFileStart(f.getName(), outputFileTermForeign.getName(), subdirName, "FOREIGN", totalCompletedConcat, totalFilesToConcat);
                                    FileReader fr = new FileReader(f.getAbsolutePath());
                                    BufferedReader br = new BufferedReader(fr);
                                    String s;
                                    while ((s = br.readLine()) != null) {
                                        if (s.contains("<?") || s.contains("</Statements>") || s.contains("<Statements>")) {
                                            continue;
                                        }
                                        fcTermForeign.write(str_to_bb(s + "\n", Charset.defaultCharset())); // write to output file
                                    }
                                    fr.close();
                                    br.close();
                                    nrStatementsTermForeign++;
                                    batchFilesTermForeign++;
                                    totalCompletedConcat++;
                                    ProgressReporter.concatenationFileDone(f.getName(), outputFileTermForeign.getName(), subdirName, "FOREIGN", f.length(), totalCompletedConcat, totalFilesToConcat);
                                }
                            }

                        }
                    } catch (FileNotFoundException e) {
                        e.printStackTrace();
                    } catch (IOException e) {
                        e.printStackTrace();
                    }
                } else {
                    try {
                        localeFisier = getStmtCountry(f, tipStatement);
                        if (localeFisier.equals("LOCAL")) {
                            if (nrStatementsOtherLocal % 2000 == 0 || nrStatementsOtherLocal == 0) {
                                //Create new file
                                nrFisiereOtherLocal++;
                                if (rafOtherLocal != null) {
                                    fcOtherLocal.write(str_to_bb("</Statements>", Charset.defaultCharset()));
                                    if (!(flOtherLocal == null)) {
                                        flOtherLocal.release();//unlock file
                                    }
                                    if (!(rafOtherLocal == null)) {
                                        rafOtherLocal.close();
                                    }
                                    if (!(fcOtherLocal == null)) {
                                        fcOtherLocal.close();
                                    }
                                    if (outputFileOtherLocal != null) {
                                        ProgressReporter.concatenationBatchDone(outputFileOtherLocal.getName(), subdirName, "LOCAL", tipStatement.toLowerCase(),
                                                batchFilesOtherLocal, outputFileOtherLocal.exists() ? outputFileOtherLocal.length() : -1L,
                                                totalCompletedConcat, totalFilesToConcat);
                                    }
                                    batchFilesOtherLocal = 0;
                                }
                                outputFileOtherLocal = new File(subfolder + "/", tipStatement + "_" + runType + "_LOCAL_" + data + "_FILE" + nrFisiereOtherLocal + ".xml");
                                ProgressReporter.concatenationBatchStart(outputFileOtherLocal.getName(), subdirName, "LOCAL", tipStatement.toLowerCase(),
                                        -1, nrFisiereOtherLocal, -1, totalCompletedConcat, totalFilesToConcat);
                                rafOtherLocal = new RandomAccessFile(outputFileOtherLocal, "rw");
                                fcOtherLocal = rafOtherLocal.getChannel();
                                flOtherLocal = fcOtherLocal.tryLock();//lock file
                                fcOtherLocal.write(str_to_bb("<?xml version=\"1.0\" encoding=\"UTF-8\" standalone=\"no\"?>\n", Charset.defaultCharset()));
                                fcOtherLocal.write(str_to_bb("<Statements>\n", Charset.defaultCharset()));

                                System.out.println(subfolder + "/" + tipStatement + "_" + runType + "_" + data + "_LOCAL_FILE" + nrFisiereOtherLocal + ".xml");
                            }

                            if (fcOtherLocal != null) {
                                ProgressReporter.concatenationFileStart(f.getName(), outputFileOtherLocal.getName(), subdirName, "LOCAL", totalCompletedConcat, totalFilesToConcat);
                                FileReader fr = new FileReader(f.getAbsolutePath());
                                BufferedReader br = new BufferedReader(fr);
                                String s;
                                while ((s = br.readLine()) != null) {
                                    if (s.contains("<?") || s.contains("</Statements>") || s.contains("<Statements>")) {
                                        continue;
                                    }
                                    fcOtherLocal.write(str_to_bb(s + "\n", Charset.defaultCharset())); // write to output file
                                }
                                fr.close();
                                br.close();
                                nrStatementsOtherLocal++;
                                batchFilesOtherLocal++;
                                totalCompletedConcat++;
                                ProgressReporter.concatenationFileDone(f.getName(), outputFileOtherLocal.getName(), subdirName, "LOCAL", f.length(), totalCompletedConcat, totalFilesToConcat);
                            }
                        } else if (localeFisier.equals("FOREIGN")) {
                            if (nrStatementsOtherForeign % 2000 == 0 || nrStatementsOtherForeign == 0) {
                                //Create new file
                                nrFisiereOtherForeign++;
                                if (rafOtherForeign != null) {
                                    fcOtherForeign.write(str_to_bb("</Statements>", Charset.defaultCharset()));
                                    if (!(flOtherForeign == null)) {
                                        flOtherForeign.release();//unlock file
                                    }
                                    if (!(rafOtherForeign == null)) {
                                        rafOtherForeign.close();
                                    }
                                    if (!(fcOtherForeign == null)) {
                                        fcOtherForeign.close();
                                    }
                                    if (outputFileOtherForeign != null) {
                                        ProgressReporter.concatenationBatchDone(outputFileOtherForeign.getName(), subdirName, "FOREIGN", tipStatement.toLowerCase(),
                                                batchFilesOtherForeign, outputFileOtherForeign.exists() ? outputFileOtherForeign.length() : -1L,
                                                totalCompletedConcat, totalFilesToConcat);
                                    }
                                    batchFilesOtherForeign = 0;
                                }
                                outputFileOtherForeign = new File(subfolder + "/", tipStatement + "_" + runType + "_FOREIGN_" + data + "_FILE" + nrFisiereOtherForeign + ".xml");
                                ProgressReporter.concatenationBatchStart(outputFileOtherForeign.getName(), subdirName, "FOREIGN", tipStatement.toLowerCase(),
                                        -1, nrFisiereOtherForeign, -1, totalCompletedConcat, totalFilesToConcat);
                                rafOtherForeign = new RandomAccessFile(outputFileOtherForeign, "rw");
                                fcOtherForeign = rafOtherForeign.getChannel();
                                flOtherForeign = fcOtherForeign.tryLock();//lock file
                                fcOtherForeign.write(str_to_bb("<?xml version=\"1.0\" encoding=\"UTF-8\" standalone=\"no\"?>\n", Charset.defaultCharset()));
                                fcOtherForeign.write(str_to_bb("<Statements>\n", Charset.defaultCharset()));

                                System.out.println(subfolder + "/" + tipStatement + "_" + runType + "_FOREIGN_" + data + "_FILE" + nrFisiereOtherForeign + ".xml");
                            }

                            if (fcOtherForeign != null) {
                                ProgressReporter.concatenationFileStart(f.getName(), outputFileOtherForeign.getName(), subdirName, "FOREIGN", totalCompletedConcat, totalFilesToConcat);
                                FileReader fr = new FileReader(f.getAbsolutePath());
                                BufferedReader br = new BufferedReader(fr);
                                String s;
                                while ((s = br.readLine()) != null) {
                                    if (s.contains("<?") || s.contains("</Statements>") || s.contains("<Statements>")) {
                                        continue;
                                    }
                                    fcOtherForeign.write(str_to_bb(s + "\n", Charset.defaultCharset())); // write to output file
                                }
                                fr.close();
                                br.close();
                                nrStatementsOtherForeign++;
                                batchFilesOtherForeign++;
                                totalCompletedConcat++;
                                ProgressReporter.concatenationFileDone(f.getName(), outputFileOtherForeign.getName(), subdirName, "FOREIGN", f.length(), totalCompletedConcat, totalFilesToConcat);
                            }
                        }

                    } catch (FileNotFoundException e) {
                        e.printStackTrace();
                    } catch (IOException e) {
                        e.printStackTrace();
                    }
                }
            }//End for parcurgere fisiere xml din subfolder
            if (rafCasaLocal != null) {
                try {
                    fcCasaLocal.write(str_to_bb("</Statements>", Charset.defaultCharset()));
                    if (!(flCasaLocal == null)) {
                        flCasaLocal.release();//unlock file
                    }
                    if (!(rafCasaLocal == null)) {
                        rafCasaLocal.close();
                    }
                    if (!(fcCasaLocal == null)) {
                        fcCasaLocal.close();
                    }
                    if (outputFileCasaLocale != null) {
                        ProgressReporter.concatenationBatchDone(outputFileCasaLocale.getName(), subdirName, "LOCAL", "casa_batch",
                                batchFilesCasaLocal, outputFileCasaLocale.exists() ? outputFileCasaLocale.length() : -1L,
                                totalCompletedConcat, totalFilesToConcat);
                    }
                } catch (IOException e) {
                    e.printStackTrace();
                }
            }
            if (rafCasaForeign != null) {
                try {
                    fcCasaForeign.write(str_to_bb("</Statements>", Charset.defaultCharset()));
                    if (!(flCasaForeign == null)) {
                        flCasaForeign.release();//unlock file
                    }
                    if (!(rafCasaForeign == null)) {
                        rafCasaForeign.close();
                    }
                    if (!(fcCasaForeign == null)) {
                        fcCasaForeign.close();
                    }
                    if (outputFileCasaForeign != null) {
                        ProgressReporter.concatenationBatchDone(outputFileCasaForeign.getName(), subdirName, "FOREIGN", "casa_batch",
                                batchFilesCasaForeign, outputFileCasaForeign.exists() ? outputFileCasaForeign.length() : -1L,
                                totalCompletedConcat, totalFilesToConcat);
                    }
                } catch (IOException e) {
                    e.printStackTrace();
                }
            }
            if (rafOtherLocal != null) {
                try {
                    fcOtherLocal.write(str_to_bb("</Statements>", Charset.defaultCharset()));
                    if (!(flOtherLocal == null)) {
                        flOtherLocal.release();//unlock file
                    }
                    if (!(rafOtherLocal == null)) {
                        rafOtherLocal.close();
                    }
                    if (!(fcOtherLocal == null)) {
                        fcOtherLocal.close();
                    }
                    if (outputFileOtherLocal != null) {
                        ProgressReporter.concatenationBatchDone(outputFileOtherLocal.getName(), subdirName, "LOCAL", tipStatement.toLowerCase(),
                                batchFilesOtherLocal, outputFileOtherLocal.exists() ? outputFileOtherLocal.length() : -1L,
                                totalCompletedConcat, totalFilesToConcat);
                    }
                } catch (IOException e) {
                    e.printStackTrace();
                }
            }
            if (rafOtherForeign != null) {
                try {
                    fcOtherForeign.write(str_to_bb("</Statements>", Charset.defaultCharset()));
                    if (!(flOtherForeign == null)) {
                        flOtherForeign.release();//unlock file
                    }
                    if (!(rafOtherForeign == null)) {
                        rafOtherForeign.close();
                    }
                    if (!(fcOtherForeign == null)) {
                        fcOtherForeign.close();
                    }
                    if (outputFileOtherForeign != null) {
                        ProgressReporter.concatenationBatchDone(outputFileOtherForeign.getName(), subdirName, "FOREIGN", tipStatement.toLowerCase(),
                                batchFilesOtherForeign, outputFileOtherForeign.exists() ? outputFileOtherForeign.length() : -1L,
                                totalCompletedConcat, totalFilesToConcat);
                    }
                } catch (IOException e) {
                    e.printStackTrace();
                }
            }
            if (rafTermLocal != null) {
                try {
                    fcTermLocal.write(str_to_bb("</Statements>", Charset.defaultCharset()));
                    if (!(flTermLocal == null)) {
                        flTermLocal.release();//unlock file
                    }
                    if (!(rafTermLocal == null)) {
                        rafTermLocal.close();
                    }
                    if (!(fcTermLocal == null)) {
                        fcTermLocal.close();
                    }
                    if (outputFileTermLocal != null) {
                        ProgressReporter.concatenationBatchDone(outputFileTermLocal.getName(), subdirName, "LOCAL", "term_batch",
                                batchFilesTermLocal, outputFileTermLocal.exists() ? outputFileTermLocal.length() : -1L,
                                totalCompletedConcat, totalFilesToConcat);
                    }
                } catch (IOException e) {
                    e.printStackTrace();
                }
            }
            if (rafTermForeign != null) {
                try {
                    fcTermForeign.write(str_to_bb("</Statements>", Charset.defaultCharset()));
                    if (!(flTermForeign == null)) {
                        flTermForeign.release();//unlock file
                    }
                    if (!(rafTermForeign == null)) {
                        rafTermForeign.close();
                    }
                    if (!(fcTermForeign == null)) {
                        fcTermForeign.close();
                    }
                    if (outputFileTermForeign != null) {
                        ProgressReporter.concatenationBatchDone(outputFileTermForeign.getName(), subdirName, "FOREIGN", "term_batch",
                                batchFilesTermForeign, outputFileTermForeign.exists() ? outputFileTermForeign.length() : -1L,
                                totalCompletedConcat, totalFilesToConcat);
                    }
                } catch (IOException e) {
                    e.printStackTrace();
                }
            }
        }//End for parcurgere subfoldere
        ProgressReporter.concatenationPhaseDone("ALL", totalCompletedConcat, totalFilesToConcat);
        if (tipStatement.equals("XMLBOV")) {
            System.out.println("NrFisiereCasaLOCAL:" + nrFisiereCasaLocal);
            System.out.println("NrFisiereCasaFOREIGN:" + nrFisiereCasaForeign);
            System.out.println("NrFisiereTermLOCAL:" + nrFisiereTermLocal);
            System.out.println("NrFisiereTermFOREIGN:" + nrFisiereTermForeign);
        } else {
            System.out.println("NrFisiere" + tipStatement + " LOCAL:" + nrFisiereOtherLocal);
            System.out.println("NrFisiere" + tipStatement + " FOREIGN:" + nrFisiereOtherForeign);
        }
    }

    public static String getStmtCountry(File xml_file, String tipStatement) {
        // Fast streaming scan of header lines to avoid full DOM + XPath parse per XML file
        String parentOpenTag = null;
        String parentCloseTag = null;
        String openTag = null;
        String closeTag = null;
        switch (tipStatement) {
            case "CASA":
            case "TERM":
            case "LOANS":
                parentOpenTag = "<CustomerAddress>";
                parentCloseTag = "</CustomerAddress>";
                openTag = "<Country>";
                closeTag = "</Country>";
                break;
            case "SOFF": //CPRD-9352
                parentOpenTag = "<customer>";
                parentCloseTag = "</customer>";
                openTag = "<CLIENT_ADDRESS_6>";
                closeTag = "</CLIENT_ADDRESS_6>";
                break;
            case "VAT":
                parentOpenTag = "<customer>";
                parentCloseTag = "</customer>";
                openTag = "<COUNTRY>";
                closeTag = "</COUNTRY>";
                break;
            default:
                break;
        }
        if (openTag != null) {
            String emptyTag = "<" + openTag.substring(1, openTag.length() - 1) + "/>";
            try (BufferedReader br = new BufferedReader(new FileReader(xml_file), 8192)) {
                String line;
                int scanned = 0;
                boolean inParent = false;
                while ((line = br.readLine()) != null && scanned < 200) {
                    scanned++;
                    int searchFrom = 0;
                    if (!inParent) {
                        int parentIdx = line.indexOf(parentOpenTag);
                        if (parentIdx < 0) {
                            continue;
                        }
                        inParent = true;
                        searchFrom = parentIdx + parentOpenTag.length();
                    }
                    int parentEnd = line.indexOf(parentCloseTag, searchFrom);
                    int start = line.indexOf(openTag, searchFrom);
                    if (start >= 0 && (parentEnd < 0 || start < parentEnd)) {
                        int valStart = start + openTag.length();
                        int end = line.indexOf(closeTag, valStart);
                        if (end >= 0 && (parentEnd < 0 || end < parentEnd)) {
                            String val = line.substring(valStart, end);
                            return "MALTA".equalsIgnoreCase(val) ? "LOCAL" : "FOREIGN";
                        }
                    }
                    int emptyIdx = line.indexOf(emptyTag, searchFrom);
                    if (emptyIdx >= 0 && (parentEnd < 0 || emptyIdx < parentEnd)) {
                        return "FOREIGN";
                    }
                    if (parentEnd >= 0) {
                        inParent = false;
                    }
                }
            } catch (Exception ignored) {
                // Fall back to DOM + XPath below
            }
        }

        String tag_value = "";
        try {
            DocumentBuilderFactory builderFactory = DocumentBuilderFactory.newInstance();
            DocumentBuilder builder = builderFactory.newDocumentBuilder();
            Document xmlDocument = builder.parse(xml_file);
            String expression = "";
            switch (tipStatement) {
                case "CASA":
                case "TERM":
                case "LOANS":
                    expression = "//Statements//Statement//Body//CustomerAddress//Country";
                    break;
                case "SOFF": //CPRD-9352
                    expression = "//Statements//doc//customer//CLIENT_ADDRESS_6";
                    break;
                case "VAT":
                    expression = "//Statements//Statement//customer//COUNTRY";
                    break;
                default:
                    break;
            }

            XPathExpression xPathExpression = XPathFactory.newInstance().newXPath().compile(expression);
            tag_value = xPathExpression.evaluate(xmlDocument);
        } catch (Exception e) {
            e.printStackTrace();
            return null;
        }

        return (tag_value.toUpperCase().equals("MALTA")) ? "LOCAL" : "FOREIGN";
    }

    //de exemplu gaseste fisierele .XML dintr-un director
    public static void parcurgereFisiereXml(String pattern, File folder, ArrayList<String> fisiere) {
        File[] list = folder.listFiles();
        if (list == null) {
            return;
        }
        for (File f : list) {
            if (f.isDirectory()) {
                parcurgereFisiereXml(pattern, f, fisiere);
            }
            if (f.isFile()) {
                if (f.getName().matches(pattern)) {
                    fisiere.add(f.getAbsolutePath());
                }
            }
        }
    }

    //gaseste toate subfolderele dintr-un director
    public static ArrayList<String> parcurgereFoldere(File folder) {
        ArrayList<String> foldere = new ArrayList<String>();
        File[] list = folder.listFiles();
        if (list == null) {
            return foldere;
        }
        for (File f : list) {
            if (f.isDirectory()) {
                foldere.add(f.getAbsolutePath());
            }
        }
        return foldere;
    }

    //Password change 12/19/2022
    public static Vector createVectorPattern(String password) {
        int pattinpass = 0;
        Vector vectorpattern = new Vector();
        Vector pattern = new Vector();
        pattern.add(2);
        pattern.add(8);
        pattern.add(3);
        pattern.add(6);

        for (int i = 0; i < password.length(); i++) {
            if (i < pattern.size()) {
                vectorpattern.add(pattern.get(i));
                if ((int) pattern.get(i) == 6) {
                    pattinpass++;
                }
            } else {
                vectorpattern.add(pattern.get(i - pattinpass * pattern.size()));
                // pattinpass arata de cate ori intra dimensiune pattern in dimensiune parola pentru a calcula ce caractere trebuiesc puse in vector pattern
                // i ajunge la 5 si dimensiune pattern este 4, trebuie pus din nou primul caracter din pattern ( 5-1*4=1; primul caracter)
                // i ajunge la 9 si dimensiune pattern este 4, trebuie pus din nou primul caracter din pattern ( 9-2*4=1; primul caracter)
                if ((int) pattern.get(i - pattinpass * pattern.size()) == 6) {
                    pattinpass++;
                }
            }
        }

        return vectorpattern;
    }

    public static String VectorToString(Vector vinput) {
        String soutput = null;

        //afisare parola ca string
        for (int k = 0; k < vinput.size(); k++) {
            if (soutput == null) {
                soutput = vinput.get(k).toString();
            } else {
                soutput += vinput.get(k).toString();
            }
        }

        return soutput;
    }

    public static String Encryption(String password) {
        String passencryptstring = null;
        Vector passencrypt = new Vector();
        Vector vectorpattern = new Vector();

        vectorpattern = createVectorPattern(password);

        for (int j = 0; j < password.length(); j++) {
            int charencrypt = 0;
            char charpass = password.charAt(j);
            charencrypt = (int) charpass + (int) vectorpattern.get(j);

            if (charencrypt > 127) {
                // daca depaseste 127 (numarul total de caractere ASCII) o ia de la caracterul ASCII 0
                charencrypt = charencrypt - 127;
            }

            passencrypt.add((char) charencrypt);
        }

        passencryptstring = VectorToString(passencrypt);

        return passencryptstring;
    }

    public static String Decryption(String password) {
        String passdecryptstring = null;
        Vector vectorpattern = new Vector();
        Vector passencrypt = new Vector();

        vectorpattern = createVectorPattern(password);

        for (int j = 0; j < password.length(); j++) {
            int chardecrypt = 0;
            char charpass = password.charAt(j);

            if (charpass < (int) vectorpattern.get(j)) {
                chardecrypt = ((int) charpass + 127) - (int) vectorpattern.get(j);
            } else {
                chardecrypt = (int) charpass - (int) vectorpattern.get(j);
            }

            passencrypt.add((char) chardecrypt);
        }

        passdecryptstring = VectorToString(passencrypt);

        return passdecryptstring;
    }

    //todo SEARCH OLD PASSWORD AND ENCRYPT WITH NEW PASSWORD
    public static String searchPassword(String word, String pathFile, String encryptpass) throws IOException {
        Scanner sc = new Scanner(new File(pathFile));
        StringBuffer buffer = new StringBuffer();
        String linereturn = null;
        boolean flag = false;

        while (sc.hasNextLine()) {
            String line = sc.nextLine();

            if (flag == true) {
                line = line.replace(line, "<password>" + encryptpass + "</password>");
                linereturn = line;
                flag = false;
            }

            if (line.indexOf(word) != -1) {
                flag = true;
            }

            buffer.append(line + System.lineSeparator());
        }

        String fileContents = buffer.toString();

        sc.close();

        FileWriter writer = new FileWriter(pathFile);
        writer.append(fileContents);
        writer.flush();


        return linereturn;
    }

    private String getNodeAttr(String attrName, Node node) {
        NamedNodeMap attrs = node.getAttributes();
        for (int y = 0; y < attrs.getLength(); y++) {
            Node attr = attrs.item(y);
            if (attr.getNodeName().equalsIgnoreCase(attrName)) {
                return attr.getNodeValue();
            }
        }
        return "";
    }

    private String getNodeAttr(String tagName, String attrName, NodeList nodes) {
        for (int x = 0; x < nodes.getLength(); x++) {
            Node node = nodes.item(x);
            if (node.getNodeName().equalsIgnoreCase(tagName)) {
                NodeList childNodes = node.getChildNodes();
                for (int y = 0; y < childNodes.getLength(); y++) {
                    Node data = childNodes.item(y);
                    if (data.getNodeType() == Node.ATTRIBUTE_NODE) {
                        if (data.getNodeName().equalsIgnoreCase(attrName))
                            return data.getNodeValue();
                    }
                }
            }
        }
        return "";
    }

    //password change
}
