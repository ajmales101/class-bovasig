package STATEMENTS;

import UTILS.REPORT_UTILS;

import java.io.File;
import java.io.FileWriter;
import java.io.IOException;
import java.io.PrintWriter;


//todo creaza si sterge un log

public class delete_file {

    private static String newLine = "\r\n";


    public static void main(String[] args){

        String datacurenta= REPORT_UTILS.formatdata();
        String pnumelog=null;
        String line=null;
        PrintWriter pwLog=null;

        pnumelog="/u01/file_exchange/bovasig/XmlOutput/LOGS/" ////"/export/home/oracle/bovasig_home/"
			+"test_delete_log_"+ REPORT_UTILS.currentDateLogName()+".log";

        //todo create file log
        try {
            line = "Info: " + "Try to create and delete this file:" + " " + datacurenta + newLine;
            FileWriter fwLog = new FileWriter(pnumelog);
            pwLog = new PrintWriter(fwLog);
            pwLog.write(line);
            pwLog.flush();


            File file=new File(pnumelog);
            System.out.println(pnumelog);
			pwLog.close();
            if (file.delete()) {
                System.out.println("File was deleted!");
            }
            else {
                System.out.println("Delete faild");
            }
            return;


        } catch (IOException e) {
            e.printStackTrace();
            return;
        }
        finally {
            pwLog.close();
        }
    }//main
}
