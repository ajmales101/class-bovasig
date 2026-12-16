import java.io.*;
import java.text.SimpleDateFormat;
import java.util.ArrayList;
import java.util.Date;



public class regenerate_batch_stmt {

    public static void main(String[] args){
        String new_path="/export/home/oracle/bovasig_home/BATCH_20200615";
        packageFiles("XMLBOV","/u01/file_exchange/bovasig/XmlOutput/CASA/20200616_20200615","BATCH",new_path);
    }

    public static void packageFiles(String tipStatement,String path,String runType,String new_director) {
        System.out.println("FILE PACK FOR "+tipStatement+" HAS STARTED!");
        //daca trebuie optimizat use bufferedwriter
        File dir = new File(path);
        Date date=new Date();
        String data="";
        //String new_director="/export/home/oracle/bovasig_home/BATCH_20200615";
        try{
            if (( new File(new_director)).exists()) {
                System.out.println("exista calea: "+new_director);
            }
            else {
                (new File(new_director)).mkdirs();
                System.out.println("s-a creat folder-ul: "+new_director);
            }
            if (!( new File(new_director)).exists()) {
                System.out.println("nu s-a putut crea : "+new_director);
                return;
            }

        }catch(Exception e){
            e.printStackTrace();
            return;
        }

        //nr statements scrise, la 2000 create new file
        int nrStatementsCasa = 0;
        int nrStatementsTerm = 0;
        int nrStatementsOther = 0;

        //nr fisiere de batch create
        int nrFisiereCasa = 0;
        int nrFisiereTerm = 0;
        int nrFisiereOther = 0;

        FileWriter fwCasa = null;
        FileWriter fwTerm = null;
        FileWriter fwOther = null;

        //Get Subfoldere din director mama
        ArrayList<String> pathSubfoldere=new ArrayList<>();
        if (dir != null) {
            //Toate subfolderele din folderul mama
            pathSubfoldere=parcurgereFoldere(dir);
        }
        else{
            System.out.println("Couldn`t package +"+tipStatement+" files!");
            return;
        }

        for(String subfolder:pathSubfoldere){

            System.out.println("Path Folder:"+subfolder);
            ArrayList<String> pathfisieree = new ArrayList<>();
            File sdir=new File(subfolder);
            //toate fisierele xml din subfolderul ala
            parcurgereFisiereXml(".*\\.xml", sdir, pathfisieree);

            data= new SimpleDateFormat("yyyyMMddHHmmss").format(date);

            nrStatementsCasa = 0;
            nrStatementsTerm = 0;
            nrStatementsOther = 0;

            //nrFisiereCasa = 0;
            //nrFisiereTerm = 0;
            //nrFisiereOther = 0;

            fwCasa = null;
            fwTerm = null;
            fwOther = null;

            //parcurge fisierele xml
            for (String pathfisier : pathfisieree) {
                File f = new File(pathfisier);
                if(tipStatement.equals("XMLBOV")) {//caz special
                    try {
                        if(f.getName().toUpperCase().contains("FILE")){
                            //ignor fisierele cu 2000 extrase facute la eod.
                            System.out.println("Nu am inclus fisierul: "+f.getName());
                            continue;
                        }
                        else {
                            if (f.getName().toUpperCase().contains("CASA")) {
                                if (nrStatementsCasa % 2000 == 0 || nrStatementsCasa == 0) {
                                    //Create new file
                                    nrFisiereCasa++;
                                    if (fwCasa != null) {
                                        fwCasa.write("</Statements>");
                                        fwCasa.close();
                                    }
                                    fwCasa = new FileWriter(/*subfolder*/new_director + "/" + "CASA_" + runType + "_" + data + "_FILE" + nrFisiereCasa + ".xml", true);
                                    fwCasa.write("<?xml version=\"1.0\" encoding=\"UTF-8\" standalone=\"no\"?>\n");
                                    fwCasa.write("<Statements>\n");
                                    System.out.println(/*subfolder*/ new_director + "/" + "CASA_" + runType + "_" + data + "_FILE" + nrFisiereCasa + ".xml");
                                    fwCasa.flush();
                                }
                                //Append to new file, introduce statement in fisierul mare
                                if (fwCasa != null) {
                                    FileReader fr = new FileReader(f.getAbsolutePath());
                                    BufferedReader br = new BufferedReader(fr);
                                    String s;
                                    while ((s = br.readLine()) != null) {
                                        if (s.contains("<?") || s.contains("</Statements>") || s.contains("<Statements>")) {
                                            continue;
                                        }
                                        fwCasa.write(s + "\n"); // write to output file
                                        fwCasa.flush();
                                    }
                                    fr.close();
                                    br.close();
                                    nrStatementsCasa++;
                                }

                            } else if (f.getName().toUpperCase().contains("TERM")) {
                                if (nrStatementsTerm % 2000 == 0 || nrStatementsTerm == 0) {
                                    //Create new file
                                    nrFisiereTerm++;
                                    if (fwTerm != null) {
                                        fwTerm.write("</Statements>");
                                        fwTerm.close();
                                    }
                                    fwTerm = new FileWriter(/*subfolder*/new_director + "/" + "TERM_" + runType + "_" + data + "_FILE" + nrFisiereTerm + ".xml", true);
                                    fwTerm.write("<?xml version=\"1.0\" encoding=\"UTF-8\" standalone=\"no\"?>\n");
                                    fwTerm.write("<Statements>\n");
                                    System.out.println(/*subfolder*/new_director + "/" + "TERM_" + runType + "_" + data + "_FILE" + nrFisiereTerm + ".xml");
                                    fwTerm.flush();
                                }
                                //Append to new file
                                if (fwTerm != null) {
                                    FileReader fr = new FileReader(f.getAbsolutePath());
                                    BufferedReader br = new BufferedReader(fr);
                                    String s;
                                    while ((s = br.readLine()) != null) {
                                        if (s.contains("<?") || s.contains("</Statements>") || s.contains("<Statements>")) {
                                            continue;
                                        }
                                        fwTerm.write(s + "\n"); // write to output file
                                        fwTerm.flush();
                                    }
                                    fr.close();
                                    br.close();
                                    nrStatementsTerm++;
                                }

                            }
                        }
                    } catch (FileNotFoundException e) {
                        e.printStackTrace();
                    } catch (IOException e) {
                        e.printStackTrace();
                    }
                }
                else{
                    try {
                        if (nrStatementsOther % 2000 == 0 || nrStatementsOther == 0) {
                            //Create new file
                            nrFisiereOther++;
                            if (fwOther != null) {
                                fwOther.write("</Statements>");
                                fwOther.close();
                            }
                            fwOther = new FileWriter(/*subfolder*/new_director+"/"+tipStatement +"_"+runType+"_"+data+"_FILE"+ nrFisiereOther+".xml", true);
                            fwOther.write("<?xml version=\"1.0\" encoding=\"UTF-8\" standalone=\"no\"?>\n");
                            fwOther.write("<Statements>\n");
                            System.out.println(/*subfolder*/new_director+"/"+tipStatement +"_"+runType+"_"+data+"_FILE"+ nrFisiereOther+".xml");
                            fwOther.flush();
                        }
                        //Append to new file
                        if (fwOther != null) {
                            FileReader fr = new FileReader(f.getAbsolutePath());
                            BufferedReader br = new BufferedReader(fr);
                            String s;
                            while ((s = br.readLine()) != null) {
                                if (s.contains("<?") || s.contains("</Statements>") || s.contains("<Statements>")) {
                                    continue;
                                }
                                fwOther.write(s+"\n"); // write to output file
                                fwOther.flush();
                            }
                            fr.close();
                            br.close();
                            nrStatementsOther++;
                        }
                    } catch (FileNotFoundException e) {
                        e.printStackTrace();
                    } catch (IOException e) {
                        e.printStackTrace();
                    }
                }
            }//End for parcurgere fisiere xml din subfolder
            if(fwCasa!=null){
                try {
                    fwCasa.write("</Statements>");
                    fwCasa.close();
                } catch (IOException e) {
                    e.printStackTrace();
                }
            }
            if(fwOther!=null){
                try {
                    fwOther.write("</Statements>");
                    fwOther.close();
                } catch (IOException e) {
                    e.printStackTrace();
                }
            }
            if(fwTerm!=null){
                try {
                    fwTerm.write("</Statements>");
                    fwTerm.close();
                } catch (IOException e) {
                    e.printStackTrace();
                }
            }
        }//End for parcurgere subfoldere
        if(tipStatement.equals("XMLBOV")) {
            System.out.println("NrFisiereCasa:" + nrFisiereCasa);
            System.out.println("NrFisiereTerm:" + nrFisiereTerm);
        }
        else{
            System.out.println("NrFisiere"+tipStatement+":" + nrFisiereOther);
        }
    }
    //de exemplu gaseste fisierele .XML dintr-un director
    public static void parcurgereFisiereXml(String pattern, File folder, ArrayList<String> fisiere){
        for(File f:folder.listFiles()){
            if(f.isDirectory()){
                parcurgereFisiereXml(pattern,f,fisiere);
            }
            if(f.isFile()){
                if(f.getName().matches(pattern)){
                    fisiere.add(f.getAbsolutePath());
                }
            }
        }
    }
    //gaseste toate subfolderele dintr-un director
    public static ArrayList<String> parcurgereFoldere(File folder){
        ArrayList<String> foldere=new ArrayList<String>();
        for(File f:folder.listFiles()){
            if(f.isDirectory()){
                foldere.add(f.getAbsolutePath());
            }
        }
        return foldere;
    }
}
