import java.io.File;
import java.io.FileWriter;
import java.io.IOException;
import javax.xml.parsers.DocumentBuilder;
import javax.xml.parsers.DocumentBuilderFactory;
import org.w3c.dom.Document;
import org.w3c.dom.Element;
import org.w3c.dom.Node;
import org.w3c.dom.NodeList;

public class InterestDiffCheck {
    public InterestDiffCheck() {

    }
    public static void main(String[] args) {
        double threshhold = 0.02D;
        FileWriter output = null;

        String mainDir="";
        if(args.length==0){
            System.out.println("NO ARGS");
            return;
        }
        else {
            mainDir = args[0];
            System.out.println(mainDir);
        }

        try {
            output = new FileWriter("int_paid_diff.txt");
        } catch (IOException var36) {
            var36.printStackTrace();
        }

        File dir;
        File[] directoryListing;
        File[] var6;
        int var7;
        int var8;
        File inputFile;
        DocumentBuilderFactory dbFactory;
        DocumentBuilder dBuilder;
        Document doc;
        NodeList nList;
        int temp;
        Node nNode;
        Node nNode2;
        Element eElement;
        Element elementSummary;
        Element esTOTIINTERESTEARN;
        Element eAcc;
        Element eAccV;
        String acc;
        String totIntEARN;
        double totIntEARNDouble;
        double sumTotIntEARNDouble;
        String totFEE;
        double totFEEDouble;
        double sumFEEDouble;
        Element eInt_Earn;
        NodeList nIPS1;
        int i;
        Node nNodeIPS1;
        Element eElementIPS1;
        Element eElementAMTIPS1;
        String amtips1;
        Double amtips1Double;
        NodeList eNSection;

        try {
            output.write("---------------------------------\n");
            output.flush();
            output.write("DIFF INT PAID\n");
            output.flush();
            output.write("---------------------------------\n\n\n");
            output.flush();

            dir = new File(mainDir);


            directoryListing = dir.listFiles();
            if (directoryListing != null) {
                var6 = directoryListing;
                var7 = directoryListing.length;

                for(var8 = 0; var8 < var7; ++var8) {
                    inputFile = var6[var8];
                    dbFactory = DocumentBuilderFactory.newInstance();
                    dBuilder = dbFactory.newDocumentBuilder();
                    doc = dBuilder.parse(inputFile);
                    doc.getDocumentElement().normalize();
                    nList = doc.getElementsByTagName("doc");
                    System.out.println("----------------------------");
                    System.out.println("DIFF INT PAID:");

                    for(temp = 0; temp < nList.getLength(); ++temp) {
                        nNode = nList.item(temp);
                        if (nNode.getNodeType() == 1) {
                            eElement = (Element)nNode;
                            elementSummary = (Element)eElement.getElementsByTagName("summary").item(0);
                            esTOTIINTERESTEARN = (Element)elementSummary.getElementsByTagName("TOTIINTERESTPAID").item(0);
                            eAcc = (Element)eElement.getElementsByTagName("account").item(0);
                            eAccV = (Element)eAcc.getElementsByTagName("ACCOUNT_IDENT_2").item(0);
                            acc = eAccV.getTextContent().substring(eAccV.getTextContent().length() - 11);
                            totIntEARN = esTOTIINTERESTEARN.getTextContent();
                            if (totIntEARN.equals("interest not applicable")) {
                                totIntEARN = "DR 0 EUR";
                            }

                            totIntEARN = totIntEARN.substring(0, totIntEARN.length() - 4);
                            totIntEARN = totIntEARN.substring(3, totIntEARN.length());
                            totIntEARNDouble = Double.valueOf(totIntEARN);
                            sumTotIntEARNDouble = 0.0D;
                            eInt_Earn = (Element)eElement.getElementsByTagName("int_paid").item(0);
                            nIPS1 = eInt_Earn.getElementsByTagName("service1");

                            for(i = 0; i < nIPS1.getLength(); ++i) {
                                nNodeIPS1 = nIPS1.item(i);
                                if (nNodeIPS1.getNodeType() == 1) {
                                    eElementIPS1 = (Element)nNodeIPS1;
                                    eElementAMTIPS1 = (Element)eElementIPS1.getElementsByTagName("amount").item(0);
                                    amtips1 = eElementAMTIPS1.getTextContent();
                                    amtips1 = amtips1.substring(0, amtips1.length() - 4);
                                    amtips1 = amtips1.substring(3, amtips1.length());
                                    amtips1Double = Double.valueOf(amtips1);
                                    sumTotIntEARNDouble += amtips1Double;
                                }
                            }

                            if (Math.abs(totIntEARNDouble - sumTotIntEARNDouble) > threshhold) {
                                output.write("Account: " + acc + "\n");
                                output.flush();
                                output.write("Summary int paid:" + totIntEARNDouble + "\n");
                                output.flush();
                                output.write("Sum int paid:" + sumTotIntEARNDouble + "\n");
                                output.flush();
                                output.write("Diff:" + Math.abs(totIntEARNDouble - sumTotIntEARNDouble) + "\n");
                                output.flush();
                                output.write("File Name:" + inputFile.getName() + "\n");
                                output.flush();
                                output.write("\n");
                                output.flush();
                                System.out.println("Account: " + acc);
                                System.out.println("Summary int paid:" + totIntEARNDouble);
                                System.out.println("Sum int paid:" + sumTotIntEARNDouble);
                                System.out.println("Diff:" + Math.abs(totIntEARNDouble - sumTotIntEARNDouble));
                                System.out.println();
                            }
                        }
                    }
                }
            }

            output.flush();
            output.close();
        } catch (Exception var38) {
            var38.printStackTrace();
        }

        try {
            output = new FileWriter("int_earn_diff.txt");
        } catch (IOException var35) {
            var35.printStackTrace();
        }

        try {
            output.write("---------------------------------\n");
            output.flush();
            output.write("Diff INT EARN\n");
            output.flush();
            output.write("---------------------------------\n\n\n");
            output.flush();
            dir = new File(mainDir);
            directoryListing = dir.listFiles();
            if (directoryListing != null) {
                var6 = directoryListing;
                var7 = directoryListing.length;

                for(var8 = 0; var8 < var7; ++var8) {
                    inputFile = var6[var8];
                    dbFactory = DocumentBuilderFactory.newInstance();
                    dBuilder = dbFactory.newDocumentBuilder();
                    doc = dBuilder.parse(inputFile);
                    doc.getDocumentElement().normalize();
                    nList = doc.getElementsByTagName("doc");
                    System.out.println("----------------------------");
                    System.out.println("DIFF INT EARN:");

                    for(temp = 0; temp < nList.getLength(); ++temp) {
                        nNode = nList.item(temp);
                        if (nNode.getNodeType() == 1) {
                            eElement = (Element)nNode;
                            elementSummary = (Element)eElement.getElementsByTagName("summary").item(0);
                            esTOTIINTERESTEARN = (Element)elementSummary.getElementsByTagName("TOTIINTERESTEARNED").item(0);
                            eAcc = (Element)eElement.getElementsByTagName("account").item(0);
                            eAccV = (Element)eAcc.getElementsByTagName("ACCOUNT_IDENT_2").item(0);
                            acc = eAccV.getTextContent().substring(eAccV.getTextContent().length() - 11);
                            totIntEARN = esTOTIINTERESTEARN.getTextContent();
                            if (totIntEARN.equals("interest not applicable")) {
                                totIntEARN = "DR 0 EUR";
                            }

                            totIntEARN = totIntEARN.substring(0, totIntEARN.length() - 4);
                            totIntEARN = totIntEARN.substring(3, totIntEARN.length());
                            totIntEARNDouble = Double.valueOf(totIntEARN);
                            sumTotIntEARNDouble = 0.0D;
                            eInt_Earn = (Element)eElement.getElementsByTagName("int_earn").item(0);
                            nIPS1 = eInt_Earn.getElementsByTagName("service1");

                            for(i = 0; i < nIPS1.getLength(); ++i) {
                                nNodeIPS1 = nIPS1.item(i);
                                if (nNodeIPS1.getNodeType() == 1) {
                                    eElementIPS1 = (Element)nNodeIPS1;
                                    eElementAMTIPS1 = (Element)eElementIPS1.getElementsByTagName("amount").item(0);
                                    amtips1 = eElementAMTIPS1.getTextContent();
                                    amtips1 = amtips1.substring(0, amtips1.length() - 4);
                                    amtips1 = amtips1.substring(3, amtips1.length());
                                    amtips1Double = Double.valueOf(amtips1);
                                    sumTotIntEARNDouble += amtips1Double;
                                }
                            }

                            if (Math.abs(totIntEARNDouble - sumTotIntEARNDouble) > threshhold) {
                                output.write("Account: " + acc + "\n");
                                output.write("Summary int earn:" + totIntEARNDouble + "\n");
                                output.flush();
                                output.write("Sum int earn:" + sumTotIntEARNDouble + "\n");
                                output.flush();
                                output.write("Diff:" + Math.abs(totIntEARNDouble - sumTotIntEARNDouble) + "\n");
                                output.flush();
                                output.write("File name:" + inputFile.getName() + "\n");
                                output.flush();
                                output.write("\n");
                                output.flush();
                                System.out.println("Account: " + acc);
                                System.out.println("Summary int earn:" + totIntEARNDouble);
                                System.out.println("Sum int earn:" + sumTotIntEARNDouble);
                                System.out.println("Diff:" + Math.abs(totIntEARNDouble - sumTotIntEARNDouble));
                                System.out.println();
                            }
                        }
                    }
                }
            }

            output.flush();
            output.close();
        } catch (Exception var37) {
            var37.printStackTrace();
        }

    }
}
