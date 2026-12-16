import CSVREPORTS.*;
import STATEMENTS.*;
import UTILS.Process;
import UTILS.REPORT_UTILS;
import UTILS.FileTransfer;
import oracle.jdbc.OracleCallableStatement;
import oracle.jdbc.OracleTypes;
import oracle.sql.NUMBER;

import java.sql.*;
import java.util.ArrayList;
import java.util.Properties;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;
import java.util.Date;
import java.text.SimpleDateFormat;

//todo 1. Ruleaza din minut in minut
//todo 2. Ia procese cu status 3 pachet rulat
//todo 3. poate fi doar un tip cu status 3 at a time
//todo 4. Scheduler oracle apeleaza pachete la EOD

public class EOD_PROCESS_HANDLER {//todo ######## poate fi facut cu threading
    public static void main(String[] args) {

     
        Connection connection;
        String cmd;
        PreparedStatement pstmt;
        OracleCallableStatement opstmt;
        ResultSet rset;

        String pdatabancara="";//todo get
        String pprevworkingday="";
        String bovasigHome="";
        Properties properties;
		String ts=new SimpleDateFormat("dd.MM.yyyy hh:mm:ss").format(new Date());


        bovasigHome = System.getenv("HOME");
        if (bovasigHome == null) {
			System.out.println("###############################");
            System.out.println("ENVIROMENT VARIABLE HOME NOT PRESENT!");
            return;
        }

        try {
            properties = REPORT_UTILS.parseInitXml("../initaplicbovasig_gsit.xml");//
        } catch (Exception e) {
			System.out.println("###############################");
            System.out.println("Error: couldn't parse the initaplicbovasig_test.xml file ");
            e.printStackTrace();
            return;
        }

		
        //todo database connection
        try {
            connection = REPORT_UTILS.getDatabaseConnection( properties.get("database").toString(), properties.get("username").toString(), properties.get("password").toString(),properties.get("ip").toString(),properties.get("port").toString());
        } catch (SQLException e) {
			System.out.println("###############################");
			ts=new SimpleDateFormat("dd.MM.yyyy hh:mm:ss").format(new Date());
			System.out.println(e.getMessage()+" "+ts);
            e.printStackTrace();
            return;
        }

        //todo ia procese de rulat cu status 3(pachet rulat)(maxim 1 per tip)
        ArrayList<Process> processesToRun=null;
        try {
            processesToRun = REPORT_UTILS.getProcessesToRunEOD(connection);//Returneaza procese cu pachetul rulat, Status 3 de fiecare tip
        }catch (SQLException e)
        {
			System.out.println("###############################");
			ts=new SimpleDateFormat("dd.MM.yyyy hh:mm:ss").format(new Date());
			System.out.println(e.getMessage()+" "+ts);
            e.printStackTrace();
            return;
        }
		boolean charge=false;
        //Pentru fiecare proces cu pachetul rulat cu succes
		for(Process p:processesToRun){
			System.out.println(p.toString());
		}

        if(processesToRun.size()!=0) {
			System.out.println("###############################");
			System.out.println("STARTED!! EOD PROCESS HANDLER!! "+ts);

            for (Process i : processesToRun) {
                System.out.println("Proces: "+i.toString());
                if (i.getType().equals("1")) {
                    System.out.println("Starting XMLBOV process");
                    XmlBOV.main(new String[]{"GSIT", "batch", String.valueOf(i.getId())});
					charge=true;
                }
                if (i.getType().equals("3")) {
                    System.out.println("Starting LoanStatement process");
                    LoanStatements.main(new String[]{"GSIT", "batch", String.valueOf(i.getId())});
					charge=true;
                }
                if(i.getType().equals("4")){
                    System.out.println("Starting corona process");
                    CORONA_FILES.main(new String[]{"GSIT",String.valueOf(i.getId())});
                }
                if(i.getType().equals("5")){
                    System.out.println("Starting fw5 process");
                    COR91_FORWARD_BANK.main(new String[]{"GSIT",String.valueOf(i.getId())});
                }
                if(i.getType().equals("6")){
                    System.out.println("Starting fw6 process");
                    COR90_FORWARD_CUST.main(new String[]{"GSIT",String.valueOf(i.getId())});
                }
                if(i.getType().equals("7")){
                    System.out.println("Starting fw7 process");
                    COR92_FORWARD_MARKET_TO_MARKET.main(new String[]{"GSIT",String.valueOf(i.getId())});
                }
                if(i.getType().equals("8")){
                    System.out.println("Starting fw8 process");
                    COR89_FORWARD_NEWUTILIZED.main(new String[]{"GSIT",String.valueOf(i.getId())});
                }
                if(i.getType().equals("9")){
                    System.out.println("Starting fw9 process");
                    COR93_FORWARD_COLLATERAL.main(new String[]{"GSIT",String.valueOf(i.getId())});
                }
                if(i.getType().equals("10")){
                    System.out.println("Starting fee process");
                    FEE_REPORTS.main(new String[]{"GSIT","batch",String.valueOf(i.getId())});
                }
                if(i.getType().equals("11")){
                    System.out.println("Starting utility process");
                    COR83_UTILITY_PAYMENTS.main(new String[]{"GSIT",String.valueOf(i.getId())});
                }
				if(i.getType().equals("14")){
                    System.out.println("Starting VAT process");
                    VAT_INVOICING.main(new String[]{"GSIT",String.valueOf(i.getId())});
                }
				
				

               /* if(i.getType().equals("12")){
                    System.out.println("Starting audit process");
                    COR31_AUDIT_SI_ACTIVITY.main(new String[]{"GSIT",String.valueOf(i.getId())});
                }*/
            }
			if(charge){
				System.out.println("STARTED BOV_CHARGES");
				BOV_charges.main(new String[]{"GSIT"});
			}


			
			ts=new SimpleDateFormat("dd.MM.yyyy hh:mm:ss").format(new Date());
			System.out.println("DONE!! EOD PROCESS HANDLER!! "+ts);

        }
        //todo inchide conex la db
        try {
            connection.close();
        } catch (SQLException e) {
			System.out.println(e.getMessage());
            e.printStackTrace();
        }

    }
}


