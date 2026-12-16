package UTILS;
import CSVREPORTS.CORONA_FILES;

import java.io.*;
import java.nio.file.Files;
import java.nio.file.Path;
import java.nio.file.Paths;
import java.nio.file.StandardCopyOption;
import java.sql.Connection;
import java.sql.ResultSet;
import java.sql.SQLException;
import java.sql.Statement;
import java.util.HashMap;
import java.util.Properties;

//todo CLASA CARE TRANSFERA FISIERE DE EX CORONA
public class FileTransfer {


    //todo 1. COPIERE CORONA FILES UNDE TREBUIE
    //todo 2. CORONA ACCOUNTS, FARA FTEST
    //todo 3. FROM SI TO LA FEE STATEMENTS


    //todo POATE FI APELATA DE SCRIPT SH CU PARAMETRII SAU DIN CLASE JAVA FUNCTIILE DE TRANSFER STATICE
    public static void main(String[] args) {
        //Argumente=Tipruile de procese care sa fie transferate momentan doar 4 (Corona)
        int tipProces;//4 5 6 ....
        String runType="GSIT";
        String bovasigHome="";
        String datacurenta="";

        Connection connection = null;//Conexiune la baza de date
        Properties properties=null;
        Statement stmt=null;
        ResultSet rs=null;


        //Verificare Argumente
        if(args.length==0){//todo ex: 4 5 6  : Fa transfer de fisiere pt corona, forward 5 si forward 6
            System.out.println("NOT ENOUGHT ARGUMENTS FOR FILE TRANSFER");
        }
        //Bovasig Home
        bovasigHome=System.getenv("HOME");
        if(bovasigHome==null){
            System.out.println("ENVIROMENT VARIABLE HOME NOT PRESENT!");
            return;
        }
        //Citire XML
        try {
            if (runType.equals("GSIT")) {
                properties = REPORT_UTILS.parseInitXml("../initaplicbovasig_gsit.xml");
            }
            else if(runType.equals("TEST")){
                properties = REPORT_UTILS.parseInitXml(bovasigHome+"../initaplicbovasig_test.xml");
            }

        }
        catch(Exception e){
            datacurenta = REPORT_UTILS.formatdata();
            System.out.print("Error: couldn't parse the initaplicbovasig.xml file " + datacurenta );
            e.printStackTrace();
            return;
        }
        //Conexiune BD
        try {
            connection = REPORT_UTILS.getDatabaseConnection(properties.get("database").toString(),properties.get("username").toString(),properties.get("password").toString(),properties.get("ip").toString(),properties.get("port").toString());
        } catch (SQLException e) {
            datacurenta = REPORT_UTILS.formatdata();
            System.out.println("Error: Connecting to Oracle database " + datacurenta );
            e.printStackTrace();
            return;
        }

        System.out.println("Incepe transferul de fisiere");
        //Pargurgere argumente, transfer fisiere pt fiecare tip de proces precizat, 4 = corona
        for (String i:args) {
            tipProces=Integer.valueOf(i);
            switch (tipProces){
                case 4:
                    try {
                        System.out.println("Se transfera corona");
                        //transferCorona(connection,properties);
                    } catch (Exception e) {
                        System.out.println("Eroare transfer corona"+e.getMessage());
                        e.printStackTrace();
                    }
                    break;
                default:
                    break;
            }
        }
    }

    //Poate fi apelata si din clasa java
    public static void transferCorona(Connection connection,String srcFilePath) throws Exception{
        //Ia FILEPATH, UNDE AU FOST SCRISE FISIERELE
        Statement stmt = connection.createStatement();
        ResultSet rs=null;
        String destFilePath="";

        //Gasire dest locatie
        HashMap<String,String> locatiiDest=new HashMap<>();
        stmt=connection.createStatement();
        rs=stmt.executeQuery("select pr_valoare1_EN,pr_valoare3_EN from bv_parametrii where pr_nume='CORONA_FILES'");
        while(rs.next()){
            locatiiDest.put(rs.getString(1),rs.getString(2));
        }
        stmt.close();
        rs.close();

        //Parcurgere fisiere din director
        File[] files = new File(srcFilePath).listFiles();
        String numeFisier="";
        Path pathFisier=null;
        for (File f:files) {
            if(!f.isDirectory()){
                //Copiere in functie de parametrii
                numeFisier=f.getName();
                numeFisier=numeFisier.substring(0,numeFisier.length()-13);//PDFGVRE... etc
                System.out.println(numeFisier);
                //todo PATH FISIER
                pathFisier=Paths.get(locatiiDest.get(numeFisier));//Path foldere
                if(!Files.exists(pathFisier)){
                    System.out.println("NU EXISTA DIRECTORUL:"+pathFisier.toString());
                    Files.createDirectories(pathFisier);
                }
                //todo FISIER
                File dest=new File(locatiiDest.get(numeFisier)+f.getName());
                //todo COPIERE FISIER CU OVERRIDE DACA EXISTA DEJA
                System.out.println(f.toPath().toString()+" "+dest.toPath().toString());
                Files.copy(f.toPath(),dest.toPath(), StandardCopyOption.REPLACE_EXISTING);//Face overide

            }
        }
    }
}
