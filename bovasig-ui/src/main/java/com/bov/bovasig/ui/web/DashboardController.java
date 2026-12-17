package com.bov.bovasig.ui.web;

import com.bov.bovasig.ui.config.BovasigProperties;
import com.bov.bovasig.ui.model.DashboardSummaryDto;
import com.bov.bovasig.ui.model.DbProcessDto;
import com.bov.bovasig.ui.model.QuartzSchedulerStatusDto;
import com.bov.bovasig.ui.model.SchedulerJobDto;
import com.bov.bovasig.ui.repository.BovasigDbRepository;
import com.bov.bovasig.ui.service.JavaJobManagerService;
import com.bov.bovasig.ui.service.QuartzJobService;
import org.quartz.SchedulerException;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

import java.util.List;
import java.util.Map;

@RestController
@RequestMapping("/api/dashboard")
public class DashboardController {

    private final BovasigProperties props;
    private final BovasigDbRepository dbRepo;
    private final JavaJobManagerService javaJobManager;
    private final QuartzJobService quartzJobService;

    public DashboardController(BovasigProperties props,
                               BovasigDbRepository dbRepo,
                               JavaJobManagerService javaJobManager,
                               QuartzJobService quartzJobService) {
        this.props = props;
        this.dbRepo = dbRepo;
        this.javaJobManager = javaJobManager;
        this.quartzJobService = quartzJobService;
    }

    @GetMapping("/summary")
    public DashboardSummaryDto summary() throws SchedulerException {
        Map<String, String> dates = dbRepo.getBankingDates();
        List<DbProcessDto> recentProcs = dbRepo.listProcesses(null, null, null, 100);
        List<DbProcessDto> activeProcs = recentProcs.stream()
                .filter(p -> p.prStatus() != 10)
                .toList();
        int runningDb = (int) activeProcs.stream().filter(p -> p.prStatus() == 2 || p.prStatus() == 4).count();
        int readyDb = (int) activeProcs.stream().filter(p -> p.prStatus() == 1 || p.prStatus() == 3).count();
        int errored = (int) recentProcs.stream().filter(p -> p.prErrors() > 0).count();

        List<SchedulerJobDto> schedJobs = dbRepo.listSchedulerJobs();
        int runningSched = (int) schedJobs.stream().filter(SchedulerJobDto::running).count();

        QuartzSchedulerStatusDto qStatus = quartzJobService.getSchedulerStatus();
        int activeQuartz = (int) qStatus.jobs().stream()
                .filter(j -> "NORMAL".equals(j.triggerState()) || "BLOCKED".equals(j.triggerState()))
                .count();

        return new DashboardSummaryDto(
                props.getEnvironment(),
                dbRepo.getDataSourceMode(),
                dates.getOrDefault("today", "-"),
                dates.getOrDefault("prevWorkingDay", "-"),
                dates.getOrDefault("nextWorkingDay", "-"),
                runningDb,
                readyDb,
                errored,
                runningSched,
                schedJobs.size(),
                javaJobManager.countRunningManagedJobs(),
                javaJobManager.discoverExternalHostProcesses().size(),
                activeQuartz,
                qStatus.totalQuartzJobs(),
                qStatus.inStandbyMode(),
                activeProcs,
                dbRepo.getRecentErrorLogs(12),
                javaJobManager.listActiveOrRecentManagedJobs(5)
        );
    }
}
