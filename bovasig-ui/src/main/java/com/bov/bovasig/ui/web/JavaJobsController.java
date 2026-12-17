package com.bov.bovasig.ui.web;

import com.bov.bovasig.ui.model.*;
import com.bov.bovasig.ui.service.JavaJobManagerService;
import com.bov.bovasig.ui.service.JobCatalogService;
import org.springframework.http.HttpHeaders;
import org.springframework.http.MediaType;
import org.springframework.http.ResponseEntity;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.Authentication;
import org.springframework.web.bind.annotation.*;
import org.springframework.web.servlet.mvc.method.annotation.SseEmitter;

import java.util.List;

@RestController
@RequestMapping("/api/java")
public class JavaJobsController {

    private final JobCatalogService catalogService;
    private final JavaJobManagerService jobManager;

    public JavaJobsController(JobCatalogService catalogService, JavaJobManagerService jobManager) {
        this.catalogService = catalogService;
        this.jobManager = jobManager;
    }

    @GetMapping("/catalog")
    public List<JavaJobCatalogItemDto> catalog() {
        return catalogService.getCatalog();
    }

    @GetMapping("/jobs")
    public List<JavaJobExecutionDto> listJobs() {
        return jobManager.listManagedJobs();
    }

    @GetMapping("/host-processes")
    public List<JavaJobExecutionDto> listExternalHostProcesses() {
        return jobManager.discoverExternalHostProcesses();
    }

    @PostMapping("/jobs/start")
    @PreAuthorize("hasAnyRole('OPERATOR','ADMIN')")
    public ActionResponseDto startJob(@RequestBody StartJavaJobRequest request, Authentication auth) {
        return jobManager.startJob(request, auth.getName());
    }

    @PostMapping("/jobs/{executionId}/stop")
    @PreAuthorize("hasAnyRole('OPERATOR','ADMIN')")
    public ActionResponseDto stopJob(@PathVariable String executionId,
                                     @RequestParam(defaultValue = "false") boolean force,
                                     @RequestParam(defaultValue = "false") boolean stopDbProcess,
                                     Authentication auth) {
        return jobManager.stopManagedJob(executionId, force, stopDbProcess, auth.getName());
    }

    @PostMapping("/jobs/{executionId}/restart")
    @PreAuthorize("hasAnyRole('OPERATOR','ADMIN')")
    public ActionResponseDto restartJob(@PathVariable String executionId,
                                        @RequestParam(defaultValue = "false") boolean force,
                                        Authentication auth) {
        return jobManager.restartManagedJob(executionId, force, auth.getName());
    }

    @PostMapping("/host-processes/{pid}/stop")
    @PreAuthorize("hasAnyRole('OPERATOR','ADMIN')")
    public ActionResponseDto stopExternalHostProcess(@PathVariable long pid,
                                                     @RequestParam(defaultValue = "false") boolean force,
                                                     Authentication auth) {
        return jobManager.stopExternalHostProcess(pid, force, auth.getName());
    }

    @GetMapping("/jobs/{executionId}/logs")
    public List<String> getLogs(@PathVariable String executionId) {
        return jobManager.getLogs(executionId);
    }

    @GetMapping("/jobs/{executionId}/progress")
    public ResponseEntity<JobProgressDto> getProgress(@PathVariable String executionId) {
        return jobManager.getJobProgress(executionId)
                .map(ResponseEntity::ok)
                .orElseGet(() -> ResponseEntity.notFound().build());
    }

    @GetMapping(value = "/jobs/{executionId}/progress/manifest", produces = "text/csv")
    public ResponseEntity<String> downloadProgressManifest(@PathVariable String executionId) {
        return jobManager.getJobProgressManifestCsv(executionId)
                .map(csv -> ResponseEntity.ok()
                        .header(HttpHeaders.CONTENT_DISPOSITION,
                                "attachment; filename=\"bovasig-progress-" + executionId + ".csv\"")
                        .contentType(MediaType.parseMediaType("text/csv; charset=UTF-8"))
                        .body(csv))
                .orElseGet(() -> ResponseEntity.notFound().build());
    }

    @GetMapping(value = "/jobs/{executionId}/stream", produces = MediaType.TEXT_EVENT_STREAM_VALUE)
    public SseEmitter streamLogs(@PathVariable String executionId) {
        return jobManager.streamLogs(executionId);
    }
}
