import UTILS.REPORT_UTILS;
import oracle.jdbc.driver.OracleDriver;

import java.io.Console;
import java.sql.Connection;
import java.sql.DriverManager;
import java.sql.PreparedStatement;
import java.sql.SQLException;
import java.util.Properties;
import java.util.Scanner;

//todo: CHANGES
//1. new password security class that updates database password and puts encrypted db password in xml
//2. added some functions to UTILS.REPORT_UTILS and changed UTILS.REPORT_UTILS.getDatabaseConnection to decrypt the password before connecting
//3. no changes are needed in the web app


//todo CLASA CARE SCHIMBA PAROLA LUI BPSECURITY IN BAZA DE DATE SI IN FISIER, DOAR CA IN FISIER ESTE ENCRYPTATA
public class Password_security {

    public static void main(String[] args) {
        String encryptpass = null;
        String decryptpass = null;
        char[] password=null;
        Connection conn = null;
        String cmd = null;
        String line = null;
        PreparedStatement pstmt = null;

        Properties properties = null;
        String enviroment = "";
        String action="";
        enviroment = args[0];//todo GSIT,TEST,DEV
        action=args[1];//todo change, encrypt
        String xmlPath = "";

        //TODO READ XML
        try {
            if (!(action.equals("change")||action.equals("encrypt"))){
                System.out.println("Error: Action argument is not (change,encrypt)");
                return;
            }
            if (enviroment.equals("GSIT")) {
                properties = REPORT_UTILS.parseInitXml("../initaplicbovasig_gsit.xml");
                xmlPath = "../initaplicbovasig_gsit.xml";
            } else if (enviroment.equals("TEST")) {
                properties = REPORT_UTILS.parseInitXml("../initaplicbovasig_test.xml");
                xmlPath = "../initaplicbovasig_test.xml";
            } else if (enviroment.equals("DEV")) {
                properties = REPORT_UTILS.parseInitXml("../initaplicbovasig_dev.xml");
                xmlPath = "../initaplicbovasig_dev.xml";
            } else {
                System.out.println("Error: No enviroment argument given (DEV,TEST,GSIT)");
                return;
            }

        } catch (Exception e) {
            System.out.println("Error: couldn't parse the initaplicbovasig file ");
            e.printStackTrace();
            return;
        }
        System.out.println("Database: " + properties.get("database").toString());
        System.out.println("Schema: " + properties.get("username").toString());
        System.out.println("Ip: " + properties.get("ip").toString());
        System.out.println("Port: " + properties.get("port").toString());
        System.out.println("System type: " + properties.get("systemtype").toString());


        if (action.equals("change")) {
            Console console = System.console();
            if (console == null) {
                System.out.println("Couldn't get Console instance");
                System.exit(0);
            }
            //TODO SYS USER PASSWORD
            char[] syspass = console.readPassword("Enter the password of SYS user: ");
            //System.out.println("sys pass: " + new String(syspass));

            try {
                DriverManager.registerDriver(new OracleDriver());
                Properties dbconndet = new Properties();
                dbconndet.put("user", "SYS as sysdba");
                dbconndet.put("password", new String(syspass));
                dbconndet.put("SetBigStringTryClob", "true");
                //conn = DriverManager.getConnection("jdbc:oracle:thin:@192.168.101.122:1521:OFSA", dbconndet);
                conn = DriverManager.getConnection("jdbc:oracle:thin:@" + properties.get("ip").toString() + ":" + properties.get("port").toString() + "/" + properties.get("database").toString(), dbconndet);
                conn.setAutoCommit(false);
                System.out.println("You have successfully connected to the SYS user.");
            } catch (Exception exp) {
                if (conn != null) {
                    try {
                        conn.close();
                    } catch (SQLException sqlexp) {
                        sqlexp.printStackTrace();
                    }
                }
                System.out.println("A connection error occurred when connecting to the sys user: " + exp.getMessage());
                return;
            }
            //todo CHANGE BOVASIG USER PASSWORD IN DATABASE
            password = console.readPassword("Enter the new password of BOVASIG user: ");
            try {
                cmd = "ALTER USER BOVASIG IDENTIFIED by " + new String(password);
                pstmt = conn.prepareStatement(cmd);
                pstmt.executeUpdate();
                pstmt.close();
                conn.commit();
                conn.close();
            } catch (Exception exp) {
                if (conn != null) {
                    try {
                        conn.close();
                    } catch (SQLException sqlexp) {
                        sqlexp.printStackTrace();
                    }
                }
                System.out.println("An error occurred when changing the password for the BOVASIG user: " + exp.getMessage());
                return;
            }
            //todo TEST BOVASIG PASSWORD CHANGE
            if (conn != null) {
                try {
                    conn.close();
                } catch (SQLException sqlexp) {
                    sqlexp.printStackTrace();
                }
            }

            try {
                Properties dbconndet = new Properties();
                dbconndet.put("user", "BOVASIG");
                dbconndet.put("password", new String(password));
                dbconndet.put("SetBigStringTryClob", "true");
                //conn = DriverManager.getConnection("jdbc:oracle:thin:@192.168.101.122:1521:OFSA", dbconndet);
                conn = DriverManager.getConnection("jdbc:oracle:thin:@" + properties.get("ip").toString() + ":" + properties.get("port").toString() + "/" + properties.get("database").toString(), dbconndet);
                System.out.println("The password has been successfully changed for the BOVASIG user.");
                conn.close();
            } catch (Exception exp) {
                if (conn != null) {
                    try {
                        conn.close();
                    } catch (SQLException sqlexp) {
                        sqlexp.printStackTrace();
                    }
                }
                System.out.println("A connection error occurred: " + exp.getMessage());
                return;
            }
        }

        //todo ENCRYPT PASS TO WRITE IN XML
        if(action.equals("encrypt")) {
            Console console = System.console();
            if (console == null) {
                System.out.println("Couldn't get Console instance");
                System.exit(0);
}
                //Scanner scan = new Scanner(System.in);
               // System.out.println("Enter the password of BOVASIG user: ");
                password = console.readPassword("Enter the password of BOVASIG user: ");
            //char[] password2 = console.readPassword("Enter the password of bovasig user: ");
                //System.out.println("sys pass: " + new String(syspass));

     //todo TEST BOVASIG PASSWORD CHANGE
                try {
                    DriverManager.registerDriver(new OracleDriver());
                    Properties dbconndet = new Properties();
                    dbconndet.put("user", "BOVASIG");
                    dbconndet.put("password", new String(password));
                    dbconndet.put("SetBigStringTryClob", "true");
                    //conn = DriverManager.getConnection("jdbc:oracle:thin:@192.168.101.122:1521:OFSA", dbconndet);
                    conn = DriverManager.getConnection("jdbc:oracle:thin:@" + properties.get("ip").toString() + ":" + properties.get("port").toString() + "/" + properties.get("database").toString(), dbconndet);
                    conn.setAutoCommit(false);
                    System.out.println("BOVASIG password it's correct.");
                } catch (Exception exp) {
                    if (conn != null) {
                        try {
                            conn.close();
                        } catch (SQLException sqlexp) {
                            sqlexp.printStackTrace();
                        }
                    }
                    System.out.println("A connection error occurred when connecting to the BOVASIG user: " + exp.getMessage());
                    return;
                }}

        encryptpass = REPORT_UTILS.Encryption(new String(password));


        try {
            line = REPORT_UTILS.searchPassword("BOVASIG", xmlPath, encryptpass);
            System.out.println("The password has been changed in the initaplicbovasig.xml file: " + line);
        } catch (Exception exp) {
            System.out.println("An error occurred when changing the password for the BOVASIG user in the XML file: " + exp.getMessage());
            return;
        }
        //System.out.println("BOVASIG NEW PASSWORD: " + new String(password));
        //System.out.println("BOVASIG NEW ENCRYPTED PASSWORD: " + encryptpass);
        //System.out.println("BOVASIG NEW DECRYPTED PASSWORD: " + decryptpass);
    }
}
