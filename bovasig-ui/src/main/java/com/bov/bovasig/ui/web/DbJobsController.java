package com.bov.bovasig.ui.web;

import com.bov.bovasig.ui.model.*;
import com.bov.bovasig.ui.repository.BovasigDbRepository;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.Authentication;
import org.springframework.web.bind.annotation.*;

import java.util.List;

@RestController
@RequestMapping("/api/db")
public class DbJobsController {

    private final BovasigDbRepository dbRepo;

    public DbJobsController(BovasigDbRepository dbRepo) {
        this.dbRepo = dbRepo;
    }

    @GetMapping("/processes")
    public List<DbProcessDto> listProcesses(
            @RequestParam(required = false) Integer prType,
            @RequestParam(required = false) Integer prStatus,
            @RequestParam(required = false) String search,
            @RequestParam(defaultValue = "100") int limit) {
        return dbRepo.listProcesses(prType, prStatus, search, limit);
    }

    @GetMapping("/processes/{id}/logs")
    public List<RunLogDto> getProcessLogs(@PathVariable long id,
                                          @RequestParam(defaultValue = "200") int limit) {
        return dbRepo.getProcessLogs(id, limit);
    }

    @GetMapping("/logs/errors")
    public List<RunLogDto> getRecentErrors(@RequestParam(defaultValue = "50") int limit) {
        return dbRepo.getRecentErrorLogs(limit);
    }

    @GetMapping("/logs/online")
    public List<RunLogDto> getOnlineLogs(@RequestParam(defaultValue = "50") int limit) {
        return dbRepo.getRecentOnlineLogs(limit);
    }

    @PostMapping("/processes/manual")
    @PreAuthorize("hasAnyRole('OPERATOR','ADMIN')")
    public ActionResponseDto createManualProcess(@RequestBody ManualProcessRequest request, Authentication auth) {
        return dbRepo.createManualProcess(request, auth.getName());
    }

    @PostMapping("/processes/{id}/stop")
    @PreAuthorize("hasAnyRole('OPERATOR','ADMIN')")
    public ActionResponseDto stopProcess(@PathVariable long id, Authentication auth) {
        return dbRepo.stopDbProcess(id, auth.getName());
    }

    @PostMapping("/processes/{id}/rerun")
    @PreAuthorize("hasAnyRole('OPERATOR','ADMIN')")
    public ActionResponseDto rerunProcess(@PathVariable long id, Authentication auth) {
        return dbRepo.rerunDbProcess(id, auth.getName());
    }

    @PostMapping("/processes/{id}/restart")
    @PreAuthorize("hasAnyRole('OPERATOR','ADMIN')")
    public ActionResponseDto restartProcess(@PathVariable long id, Authentication auth) {
        return dbRepo.restartDbProcess(id, auth.getName());
    }

    @GetMapping("/scheduler/jobs")
    public List<SchedulerJobDto> listSchedulerJobs() {
        return dbRepo.listSchedulerJobs();
    }

    @GetMapping("/scheduler/jobs/{jobName}/history")
    public List<SchedulerRunDetailDto> schedulerJobHistory(@PathVariable String jobName,
                                                           @RequestParam(defaultValue = "50") int limit) {
        return dbRepo.getSchedulerJobHistory(jobName, limit);
    }

    @PostMapping("/scheduler/jobs/{jobName}/run")
    @PreAuthorize("hasAnyRole('OPERATOR','ADMIN')")
    public ActionResponseDto runSchedulerJob(@PathVariable String jobName, Authentication auth) {
        return dbRepo.runSchedulerJob(jobName, auth.getName());
    }

    @PostMapping("/scheduler/jobs/{jobName}/stop")
    @PreAuthorize("hasAnyRole('OPERATOR','ADMIN')")
    public ActionResponseDto stopSchedulerJob(@PathVariable String jobName,
                                              @RequestParam(defaultValue = "false") boolean force,
                                              Authentication auth) {
        return dbRepo.stopSchedulerJob(jobName, force, auth.getName());
    }

    @PostMapping("/scheduler/jobs/{jobName}/restart")
    @PreAuthorize("hasAnyRole('OPERATOR','ADMIN')")
    public ActionResponseDto restartSchedulerJob(@PathVariable String jobName,
                                                 @RequestParam(defaultValue = "false") boolean force,
                                                 Authentication auth) {
        return dbRepo.restartSchedulerJob(jobName, force, auth.getName());
    }

    @PostMapping("/scheduler/jobs/{jobName}/enable")
    @PreAuthorize("hasAnyRole('OPERATOR','ADMIN')")
    public ActionResponseDto enableSchedulerJob(@PathVariable String jobName, Authentication auth) {
        return dbRepo.setSchedulerJobEnabled(jobName, true, auth.getName());
    }

    @PostMapping("/scheduler/jobs/{jobName}/disable")
    @PreAuthorize("hasAnyRole('OPERATOR','ADMIN')")
    public ActionResponseDto disableSchedulerJob(@PathVariable String jobName, Authentication auth) {
        return dbRepo.setSchedulerJobEnabled(jobName, false, auth.getName());
    }
}
