package com.bov.bovasig.ui.service;

import org.springframework.stereotype.Component;

import java.time.Instant;
import java.time.ZoneId;
import java.time.format.DateTimeFormatter;
import java.util.Map;
import java.util.concurrent.ConcurrentHashMap;
import java.util.concurrent.atomic.AtomicLong;

@Component
public class QuartzRuntimeRegistry {

    private static final DateTimeFormatter TS = DateTimeFormatter.ofPattern("yyyy-MM-dd HH:mm:ss")
            .withZone(ZoneId.systemDefault());

    private final Map<String, JobRuntimeState> states = new ConcurrentHashMap<>();

    public JobRuntimeState stateOf(String jobName) {
        return states.computeIfAbsent(jobName, k -> new JobRuntimeState());
    }

    public void markStarted(String jobName, String executionId, String message) {
        JobRuntimeState s = stateOf(jobName);
        s.activeExecutionId = executionId;
        s.lastStatus = "RUNNING";
        s.lastMessage = message;
        s.lastRunAt = TS.format(Instant.now());
        s.runCount.incrementAndGet();
    }

    public void markSkipped(String jobName, String reason) {
        JobRuntimeState s = stateOf(jobName);
        s.lastStatus = "SKIPPED";
        s.lastMessage = reason;
        s.lastRunAt = TS.format(Instant.now());
        s.skipCount.incrementAndGet();
    }

    public void markFinished(String jobName, String status, String message) {
        JobRuntimeState s = stateOf(jobName);
        s.activeExecutionId = null;
        s.lastStatus = status;
        s.lastMessage = message;
        if ("FAILED".equalsIgnoreCase(status)) {
            s.failureCount.incrementAndGet();
        }
    }

    public static class JobRuntimeState {
        public volatile String activeExecutionId;
        public volatile String lastStatus = "IDLE";
        public volatile String lastMessage = "Not executed yet";
        public volatile String lastRunAt;
        public final AtomicLong runCount = new AtomicLong(0);
        public final AtomicLong skipCount = new AtomicLong(0);
        public final AtomicLong failureCount = new AtomicLong(0);
    }
}
