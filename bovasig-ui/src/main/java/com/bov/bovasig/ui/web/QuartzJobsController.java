package com.bov.bovasig.ui.web;

import com.bov.bovasig.ui.model.ActionResponseDto;
import com.bov.bovasig.ui.model.CreateQuartzJobRequest;
import com.bov.bovasig.ui.model.QuartzScheduleRequest;
import com.bov.bovasig.ui.model.QuartzSchedulerStatusDto;
import com.bov.bovasig.ui.service.QuartzJobService;
import org.quartz.SchedulerException;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.Authentication;
import org.springframework.web.bind.annotation.*;

import java.util.Map;

@RestController
@RequestMapping("/api/quartz")
public class QuartzJobsController {

    private final QuartzJobService quartzService;

    public QuartzJobsController(QuartzJobService quartzService) {
        this.quartzService = quartzService;
    }

    @GetMapping("/status")
    public QuartzSchedulerStatusDto status() throws SchedulerException {
        return quartzService.getSchedulerStatus();
    }

    @GetMapping("/validate-cron")
    public Map<String, Object> validateCron(@RequestParam String expression) {
        return quartzService.validateCron(expression);
    }

    @PostMapping("/jobs/{jobName}/trigger")
    @PreAuthorize("hasAnyRole('OPERATOR','ADMIN')")
    public ActionResponseDto triggerNow(@PathVariable String jobName, Authentication auth) throws SchedulerException {
        return quartzService.triggerJobNow(jobName, auth.getName());
    }

    @PostMapping("/jobs/{jobName}/stop")
    @PreAuthorize("hasAnyRole('OPERATOR','ADMIN')")
    public ActionResponseDto stop(@PathVariable String jobName,
                                  @RequestParam(defaultValue = "false") boolean force,
                                  Authentication auth) throws SchedulerException {
        return quartzService.stopRunningJob(jobName, force, auth.getName());
    }

    @PostMapping("/jobs/{jobName}/restart")
    @PreAuthorize("hasAnyRole('OPERATOR','ADMIN')")
    public ActionResponseDto restart(@PathVariable String jobName,
                                     @RequestParam(defaultValue = "false") boolean force,
                                     Authentication auth) throws SchedulerException {
        return quartzService.restartJob(jobName, force, auth.getName());
    }

    @PostMapping("/jobs/{jobName}/pause")
    @PreAuthorize("hasAnyRole('OPERATOR','ADMIN')")
    public ActionResponseDto pause(@PathVariable String jobName) throws SchedulerException {
        return quartzService.pauseJob(jobName);
    }

    @PostMapping("/jobs/{jobName}/resume")
    @PreAuthorize("hasAnyRole('OPERATOR','ADMIN')")
    public ActionResponseDto resume(@PathVariable String jobName) throws SchedulerException {
        return quartzService.resumeJob(jobName);
    }

    @PostMapping("/jobs/resume-all")
    @PreAuthorize("hasAnyRole('OPERATOR','ADMIN')")
    public ActionResponseDto resumeAll() throws SchedulerException {
        return quartzService.resumeAllJobs();
    }

    @PostMapping("/jobs/pause-all")
    @PreAuthorize("hasAnyRole('OPERATOR','ADMIN')")
    public ActionResponseDto pauseAll() throws SchedulerException {
        return quartzService.pauseAllJobs();
    }

    @PutMapping("/jobs/{jobName}/schedule")
    @PreAuthorize("hasRole('ADMIN')")
    public ActionResponseDto reschedule(@PathVariable String jobName,
                                        @RequestBody QuartzScheduleRequest request) throws SchedulerException {
        return quartzService.rescheduleJob(jobName, request);
    }

    @PostMapping("/jobs")
    @PreAuthorize("hasRole('ADMIN')")
    public ActionResponseDto createJob(@RequestBody CreateQuartzJobRequest request) throws SchedulerException {
        return quartzService.createCustomJob(request);
    }

    @DeleteMapping("/jobs/{jobName}")
    @PreAuthorize("hasRole('ADMIN')")
    public ActionResponseDto deleteJob(@PathVariable String jobName) throws SchedulerException {
        return quartzService.deleteJob(jobName);
    }

    @PostMapping("/standby")
    @PreAuthorize("hasRole('ADMIN')")
    public ActionResponseDto standby() throws SchedulerException {
        return quartzService.setSchedulerStandby(true);
    }

    @PostMapping("/start")
    @PreAuthorize("hasRole('ADMIN')")
    public ActionResponseDto startScheduler() throws SchedulerException {
        return quartzService.setSchedulerStandby(false);
    }
}
