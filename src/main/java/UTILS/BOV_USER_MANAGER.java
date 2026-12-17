package UTILS;

import oracle.jdbc.OracleCallableStatement;
import org.xml.sax.SAXException;

import java.io.IOException;
import java.sql.Connection;
import java.sql.PreparedStatement;
import java.sql.ResultSet;
import java.sql.SQLException;
import java.text.SimpleDateFormat;
import java.util.Date;
import java.util.Properties;

//apelat ENVIROMENT OPERATION USERNAME (OPTIONAL PASSWORD)
public class BOV_USER_MANAGER {
    public static void main(String[] args) {


        Connection connection;
        String cmd;
        PreparedStatement pstmt;
        OracleCallableStatement opstmt;
        ResultSet rset;
        Properties properties=null;


        String operation="";//CREATE_USER,DELETE_USER,RESET_PASSWORD
        String userName="";
        String password="";
        String env="";
        Encrypt encrypt;
        String parolaEncrypted="";
        int nrRows=0;
        boolean generare=true;

        //argumente
        if(args.length<3){
            System.out.println("At least 3 arguments are requiered (ENVIROMENT,OPERATION and USERNAME)");
            return;
        }

        env=args[0];
        operation = args[1];
        userName = args[2];

        if(args.length>3){
            password=args[3];
            generare=false;
        }

        if(userName.length()==0||userName.length()>15){
            System.out.println("User name can have a maximum of 15 characters!");
            return;
        }

        //CONEXIUNEA
        if(!env.equals("PROD")&&!env.equals("TEST")&&!env.equals("DEV")){
            System.out.println("env must be TEST,PROD or DEV!");
            return;
        }
        switch (env){
            case "PROD":
                try {
                    properties = REPORT_UTILS.parseInitXml("../initaplicbovasig_gsit.xml");//
                } catch (Exception e) {
                    System.out.println("###############################");
                    System.out.println("Error: couldn't parse the initaplicbovasig_gsit.xml file ");
                    e.printStackTrace();
                    return;
                }
                break;
            case "TEST":
                try {
                    properties = REPORT_UTILS.parseInitXml("../initaplicbovasig_test.xml");//
                } catch (Exception e) {
                    System.out.println("###############################");
                    System.out.println("Error: couldn't parse the initaplicbovasig_test.xml file ");
                    e.printStackTrace();
                    return;
                }
                break;
            case "DEV":
                try {
                    properties = REPORT_UTILS.parseInitXml("../initaplicbovasig_dev.xml");//
                } catch (Exception e) {
                    System.out.println("###############################");
                    System.out.println("Error: couldn't parse the initaplicbovasig_dev.xml file ");
                    e.printStackTrace();
                    return;
                }
                break;
            default:
                System.out.println("Didn`t connect to the database! Exiting...");
                return;
        }
        try {
            connection = REPORT_UTILS.getDatabaseConnection(properties.get("database").toString(), properties.get("username").toString(), properties.get("password").toString(), properties.get("ip").toString(), properties.get("port").toString());
        } catch (SQLException e) {
            System.out.println("###############################");
            System.out.println(e.getMessage());
            e.printStackTrace();
            return;
        }
        String bovsecuritySchema = "BOVASIG";
        try {
            bovsecuritySchema = REPORT_UTILS.getBovsecuritySchemaName(connection);
        } catch (Exception e) {
            System.out.println("Warning: could not resolve BOVSECURITY schema, defaulting to BOVASIG: " + e.getMessage());
        }
        //OPERATIA
        encrypt = new Encrypt();
        switch (operation){
            case "CREATE_USER":
                //INSERT IN BAZA DE DATE
                try {
                    //generate password
                    if(password.equals("")) {
                        cmd = "select round(dbms_random.value(10, 99))||dbms_random.string('A', 6) from dual";
                        pstmt = connection.prepareStatement(cmd);
                        rset = pstmt.executeQuery();
                        while (rset.next()) {
                            password = rset.getString(1);
                        }
                        rset.close();
                        pstmt.close();
                    }

                    //encrypt password
                    encrypt.setPassword(password) ;
                    parolaEncrypted=encrypt.new2Password(password);

                    //insert
                    pstmt=connection.prepareStatement("insert into " + bovsecuritySchema + ".h_utilizatori(utilizator,id,nume,prenume,cod_sucursala,blocat," +
                            "creat_de,creat_la,autentificari_esuate,regenerat) " +
                            "values(?,?,'temp','temp','0','NU','BOV_USER_MANAGER',sysdate,0,"+(generare==true?"'1'":"''")+")");
                    pstmt.setString(1,userName);
                    pstmt.setString(2,parolaEncrypted);
                    nrRows=pstmt.executeUpdate();
                    connection.commit();
                    pstmt.close();
                    connection.close();
                } catch (SQLException e) {
                    e.printStackTrace();
                    System.out.println("SQL ERROR INSERTING USER!");
                    return;

                }
                if(nrRows!=0){
                    System.out.println("NEW USER ID: "+userName);
                    System.out.println("NEW USER PASSWORD: "+password);
                    return;
                }
                else{
                    System.out.println("DIDN`T INSERT USER!");
                    return;
                }
            case "RESET_PASSWORD":
                //UPDATE IN BAZA DE DATE
                try {
                    //generate password
                    if(password.equals("")) {
                        cmd = "select round(dbms_random.value(10, 99))||dbms_random.string('A', 6) from dual";
                        pstmt = connection.prepareStatement(cmd);
                        rset = pstmt.executeQuery();
                        while (rset.next()) {
                            password = rset.getString(1);
                        }
                        rset.close();
                        pstmt.close();
                    }

                    encrypt.setPassword(password) ;
                    parolaEncrypted=encrypt.new2Password(password);

                    pstmt=connection.prepareStatement("update " + bovsecuritySchema + ".h_utilizatori set id=?,modificat_la=sysdate,modificat_de='BOV_USER_MANAGER'," +
                            " blocat='NU', autentificari_esuate=0,regenerat="+
                            (generare==true?"'1'":"''")+" where utilizator=?");
                    pstmt.setString(1,parolaEncrypted);
                    pstmt.setString(2,userName);
                    nrRows=pstmt.executeUpdate();
                    connection.commit();
                    pstmt.close();
                    connection.close();
                } catch (SQLException e) {
                    e.printStackTrace();
                    System.out.println("SQL ERROR UPDATING USER!");
                    return;
                }
                if(nrRows!=0){
                    System.out.println("USER ID: "+userName);
                    System.out.println("USER PASSWORD: "+password);
                    return;
                }
                else{
                    System.out.println("USER DOES NOT EXIST!");
                    return;
                }
            default:
                System.out.println("The requested operation : "+operation+" is not supported!");
                return;
        }
    }
}
