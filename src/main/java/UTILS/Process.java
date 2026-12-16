package UTILS;

//clasa model pentru un proces din BV_PROCESE
public class Process {
    private long id;
    private String bankDate="";
    private String status="";
    private String type="";
    private int errors=0;
    private String started="";
    private String ended="";
    private String branch="";
    private String contadhoc="";
    private String reason="";
    private String runType="";

    public Process(long id, String bankDate, String status, String type, int errors, String started, String ended, String branch, String contadhoc, String reason, String runType) {


        this.id = id;
        this.bankDate = (bankDate==null ? "" : bankDate);
        this.status = (status==null ? "" : status);
        this.type = type;
        this.errors = errors;
        this.started = (started==null ? "" : started);
        this.ended = (ended==null ? "" : ended);
        this.branch = (branch==null ? "" : branch);
        this.contadhoc = (contadhoc==null ? "" : contadhoc);
        this.reason = (reason==null ? "" : reason);
        this.runType = (runType==null ? "" : runType);


    }

    public Process(){

    }

    @Override
    public String toString() {
        return "Process{" +
                "id=" + id +
                ", bankDate='" + bankDate + '\'' +
                ", status='" + status + '\'' +
                ", type='" + type + '\'' +
                ", errors=" + errors +
                ", started='" + started + '\'' +
                ", ended='" + ended + '\'' +
                ", branch='" + branch + '\'' +
                ", contadhoc='" + contadhoc + '\'' +
                ", reason='" + reason + '\'' +
                ", runType='" + runType + '\'' +
                '}';
    }

    public long getId() {
        return id;
    }

    public void setId(long id) {
        this.id = id;
    }

    public String getBankDate() {
        return bankDate;
    }

    public void setBankDate(String bankDate) {
        this.bankDate = bankDate;
    }

    public String getStatus() {
        return status;
    }

    public void setStatus(String status) {
        this.status = status;
    }

    public String getType() {
        return type;
    }

    public void setType(String type) {
        this.type = type;
    }

    public int getErrors() {
        return errors;
    }

    public void setErrors(int errors) {
        this.errors = errors;
    }

    public String getStarted() {
        return started;
    }

    public void setStarted(String started) {
        this.started = started;
    }

    public String getEnded() {
        return ended;
    }

    public void setEnded(String ended) {
        this.ended = ended;
    }

    public String getBranch() {
        return branch;
    }

    public void setBranch(String branch) {
        this.branch = branch;
    }

    public String getContadhoc() {
        return contadhoc;
    }

    public void setContadhoc(String contadhoc) {
        this.contadhoc = contadhoc;
    }

    public String getReason() {
        return reason;
    }

    public void setReason(String reason) {
        this.reason = reason;
    }

    public String getRunType() {
        return runType;
    }

    public void setRunType(String runType) {
        this.runType = runType;
    }
}
