package com.bov.bovasig.ui.config;

import org.springframework.boot.context.properties.ConfigurationProperties;

import java.util.ArrayList;
import java.util.List;

@ConfigurationProperties(prefix = "bovasig")
public class BovasigProperties {

    private String environment = "GSIT";
    private String fcubsSchema = "";
    private String bovsecuritySchema = "";
    private String javaExecutable = "java";
    private String jarPath = "../target/class-bovasig.jar";
    private String workingDir = "..";
    private int maxLogLinesPerJob = 2000;
    private boolean mockJobExecution = true;
    private QuartzSettings quartz = new QuartzSettings();
    private List<String> corsAllowedOrigins = new ArrayList<>();
    private List<UserAccount> users = new ArrayList<>();

    public static class QuartzSettings {
        /** When true, all jobs with enabled=true begin firing automatically on startup. */
        private boolean autoStartSchedules = false;
        private List<QuartzJobDefinition> jobs = new ArrayList<>();

        public boolean isAutoStartSchedules() { return autoStartSchedules; }
        public void setAutoStartSchedules(boolean autoStartSchedules) { this.autoStartSchedules = autoStartSchedules; }
        public List<QuartzJobDefinition> getJobs() { return jobs; }
        public void setJobs(List<QuartzJobDefinition> jobs) { this.jobs = jobs; }
    }

    public static class QuartzJobDefinition {
        private String name;
        private String jobKey;
        private String cron;
        private String environment;
        private String mode;
        private boolean highMemory;
        private boolean blockDuringEod;
        private boolean enabled = true;
        private String replacesCronScript;

        public String getName() { return name; }
        public void setName(String name) { this.name = name; }
        public String getJobKey() { return jobKey; }
        public void setJobKey(String jobKey) { this.jobKey = jobKey; }
        public String getCron() { return cron; }
        public void setCron(String cron) { this.cron = cron; }
        public String getEnvironment() { return environment; }
        public void setEnvironment(String environment) { this.environment = environment; }
        public String getMode() { return mode; }
        public void setMode(String mode) { this.mode = mode; }
        public boolean isHighMemory() { return highMemory; }
        public void setHighMemory(boolean highMemory) { this.highMemory = highMemory; }
        public boolean isBlockDuringEod() { return blockDuringEod; }
        public void setBlockDuringEod(boolean blockDuringEod) { this.blockDuringEod = blockDuringEod; }
        public boolean isEnabled() { return enabled; }
        public void setEnabled(boolean enabled) { this.enabled = enabled; }
        public String getReplacesCronScript() { return replacesCronScript; }
        public void setReplacesCronScript(String replacesCronScript) { this.replacesCronScript = replacesCronScript; }
    }

    public static class UserAccount {
        private String username;
        private String password;
        private String displayName;
        private List<String> roles = new ArrayList<>();

        public String getUsername() { return username; }
        public void setUsername(String username) { this.username = username; }
        public String getPassword() { return password; }
        public void setPassword(String password) { this.password = password; }
        public String getDisplayName() { return displayName; }
        public void setDisplayName(String displayName) { this.displayName = displayName; }
        public List<String> getRoles() { return roles; }
        public void setRoles(List<String> roles) { this.roles = roles; }
    }

    public String getEnvironment() { return environment; }
    public void setEnvironment(String environment) { this.environment = environment; }
    public String getFcubsSchema() { return fcubsSchema; }
    public void setFcubsSchema(String fcubsSchema) { this.fcubsSchema = fcubsSchema; }
    public String getBovsecuritySchema() { return bovsecuritySchema; }
    public void setBovsecuritySchema(String bovsecuritySchema) { this.bovsecuritySchema = bovsecuritySchema; }
    public String getJavaExecutable() { return javaExecutable; }
    public void setJavaExecutable(String javaExecutable) { this.javaExecutable = javaExecutable; }
    public String getJarPath() { return jarPath; }
    public void setJarPath(String jarPath) { this.jarPath = jarPath; }
    public String getWorkingDir() { return workingDir; }
    public void setWorkingDir(String workingDir) { this.workingDir = workingDir; }
    public int getMaxLogLinesPerJob() { return maxLogLinesPerJob; }
    public void setMaxLogLinesPerJob(int maxLogLinesPerJob) { this.maxLogLinesPerJob = maxLogLinesPerJob; }
    public boolean isMockJobExecution() { return mockJobExecution; }
    public void setMockJobExecution(boolean mockJobExecution) { this.mockJobExecution = mockJobExecution; }
    public QuartzSettings getQuartz() { return quartz; }
    public void setQuartz(QuartzSettings quartz) { this.quartz = quartz; }
    public List<String> getCorsAllowedOrigins() { return corsAllowedOrigins; }
    public void setCorsAllowedOrigins(List<String> corsAllowedOrigins) { this.corsAllowedOrigins = corsAllowedOrigins; }
    public List<UserAccount> getUsers() { return users; }
    public void setUsers(List<UserAccount> users) { this.users = users; }
}
