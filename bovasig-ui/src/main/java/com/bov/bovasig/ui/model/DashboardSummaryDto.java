package com.bov.bovasig.ui.model;

import java.util.List;

public record DashboardSummaryDto(
        String environment,
        String dataSourceMode,
        String bankingDate,
        String prevWorkingDay,
        String nextWorkingDay,
        int runningDbProcesses,
        int readyDbProcesses,
        int erroredDbProcessesToday,
        int runningSchedulerJobs,
        int totalSchedulerJobs,
        int runningJavaJobs,
        int externalHostJavaProcesses,
        int activeQuartzSchedules,
        int totalQuartzSchedules,
        boolean quartzInStandby,
        List<DbProcessDto> activeProcesses,
        List<RunLogDto> recentErrors,
        List<JavaJobExecutionDto> activeJavaJobs
) {}
