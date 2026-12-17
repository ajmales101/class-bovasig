package com.bov.bovasig.ui;

import com.bov.bovasig.ui.model.JobProgressDto;
import com.bov.bovasig.ui.service.JobProgressTracker;
import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.autoconfigure.web.servlet.AutoConfigureMockMvc;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.http.MediaType;
import org.springframework.security.test.context.support.WithMockUser;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.MvcResult;

import static org.junit.jupiter.api.Assertions.*;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.*;

@SpringBootTest
@AutoConfigureMockMvc
class JobProgressTrackingTests {

    @Autowired
    private MockMvc mockMvc;

    @Autowired
    private ObjectMapper objectMapper;

    @Test
    void progressTrackerTracksFileGenerationAndMultiCategoryConcatenationAccurately() {
        JobProgressTracker tracker = new JobProgressTracker("xml-bov", "batch", System.currentTimeMillis());

        tracker.processLine("@@BOVASIG_PROGRESS|phase=GENERATION|event=PHASE_START|completed=0|total=4|percent=0.0|dir=/out/20260402");
        tracker.processLine("@@BOVASIG_PROGRESS|phase=GENERATION|event=FILE_START|file=group_by_ADDRESS/casa_batch_LOCAL_101.xml|dir=/out/20260402|account=400101|completed=0|total=4");

        JobProgressDto midGen = tracker.toDto(true);
        assertEquals("GENERATION", midGen.currentPhase());
        assertEquals("group_by_ADDRESS/casa_batch_LOCAL_101.xml", midGen.currentFile());
        assertEquals(0, midGen.generation().completedFiles());
        assertEquals(4, midGen.generation().totalFiles());
        assertEquals("PROCESSING", midGen.recentFiles().get(0).status());

        tracker.processLine("@@BOVASIG_PROGRESS|phase=GENERATION|event=FILE_DONE|file=group_by_ADDRESS/casa_batch_LOCAL_101.xml|dir=/out/20260402|account=400101|records=12|bytes=4096|completed=1|total=4");
        tracker.processLine("@@BOVASIG_PROGRESS|phase=GENERATION|event=FILE_DONE|file=group_by_ADDRESS/casa_batch_FOREIGN_102.xml|dir=/out/20260402|account=400102|records=8|bytes=2048|completed=2|total=4");
        tracker.processLine("@@BOVASIG_PROGRESS|phase=GENERATION|event=PHASE_DONE|completed=4|total=4|percent=100.0");

        // Concatenation FOREIGN + LOCAL
        tracker.processLine("@@BOVASIG_PROGRESS|phase=CONCATENATION|event=PHASE_START|category=FOREIGN|completed=0|total=1|totalBatches=1|percent=0.0|dir=/out/20260402");
        tracker.processLine("@@BOVASIG_PROGRESS|phase=CONCATENATION|event=BATCH_START|outputFile=CASA_BATCH_FOREIGN_20260402_FILE1.xml|dir=group_by_ADDRESS|category=FOREIGN|prefix=casa_batch|chunkSize=1|batchIndex=1|totalBatches=1|completed=0|total=1");
        tracker.processLine("@@BOVASIG_PROGRESS|phase=CONCATENATION|event=FILE_START|file=casa_batch_FOREIGN_102.xml|target=CASA_BATCH_FOREIGN_20260402_FILE1.xml|dir=group_by_ADDRESS|category=FOREIGN|completed=0|total=1");

        JobProgressDto midConcat = tracker.toDto(true);
        assertEquals("CONCATENATION", midConcat.currentPhase());
        assertEquals("FOREIGN", midConcat.currentCategory());
        assertEquals("casa_batch_FOREIGN_102.xml", midConcat.currentFile());
        assertEquals("CASA_BATCH_FOREIGN_20260402_FILE1.xml", midConcat.currentTargetBatch());
        assertEquals(1, midConcat.concatBatches().size());
        assertEquals("BUILDING", midConcat.concatBatches().get(0).status());

        tracker.processLine("@@BOVASIG_PROGRESS|phase=CONCATENATION|event=FILE_DONE|file=casa_batch_FOREIGN_102.xml|target=CASA_BATCH_FOREIGN_20260402_FILE1.xml|dir=group_by_ADDRESS|category=FOREIGN|bytes=2048|completed=1|total=1");
        tracker.processLine("@@BOVASIG_PROGRESS|phase=CONCATENATION|event=BATCH_DONE|outputFile=CASA_BATCH_FOREIGN_20260402_FILE1.xml|dir=group_by_ADDRESS|category=FOREIGN|prefix=casa_batch|filesInBatch=1|bytes=2300|completed=1|total=1");
        tracker.processLine("@@BOVASIG_PROGRESS|phase=CONCATENATION|event=PHASE_DONE|category=FOREIGN|completed=1|total=1|percent=100.0");

        tracker.processLine("@@BOVASIG_PROGRESS|phase=CONCATENATION|event=PHASE_START|category=LOCAL|completed=0|total=3|totalBatches=1|percent=0.0|dir=/out/20260402");
        tracker.processLine("@@BOVASIG_PROGRESS|phase=CONCATENATION|event=BATCH_START|outputFile=CASA_BATCH_LOCAL_20260402_FILE1.xml|dir=group_by_ADDRESS|category=LOCAL|prefix=casa_batch|chunkSize=3|batchIndex=1|totalBatches=1|completed=0|total=3");
        tracker.processLine("@@BOVASIG_PROGRESS|phase=CONCATENATION|event=FILE_DONE|file=casa_batch_LOCAL_101.xml|target=CASA_BATCH_LOCAL_20260402_FILE1.xml|dir=group_by_ADDRESS|category=LOCAL|bytes=4096|completed=1|total=3");

        JobProgressDto localMid = tracker.toDto(true);
        assertEquals(2, localMid.concatenation().completedFiles());
        assertEquals(4, localMid.concatenation().totalFiles());
        assertEquals(50.0, localMid.concatenation().percent(), 0.1);
        assertEquals(2, localMid.categoryBreakdown().size());

        tracker.markTerminalStatus("COMPLETED");
        JobProgressDto done = tracker.toDto(true);
        assertEquals(100.0, done.overallPercent(), 0.01);
        assertEquals("COMPLETED", done.currentPhase());

        String csv = tracker.toCsvManifest();
        assertTrue(csv.contains("CASA_BATCH_FOREIGN_20260402_FILE1.xml"));
        assertTrue(csv.contains("group_by_ADDRESS/casa_batch_LOCAL_101.xml"));
    }

    @Test
    @WithMockUser(username = "operator", roles = {"OPERATOR", "VIEWER"})
    void startJavaJobExposesLiveProgressEndpointAndCsvManifest() throws Exception {
        MvcResult startRes = mockMvc.perform(post("/api/java/jobs/start")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"jobKey\":\"bov-charges\",\"environment\":\"GSIT\",\"highMemory\":false,\"createManualDbProcess\":false}"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.success").value(true))
                .andExpect(jsonPath("$.data.executionId").exists())
                .andExpect(jsonPath("$.data.progress").exists())
                .andReturn();

        JsonNode root = objectMapper.readTree(startRes.getResponse().getContentAsString());
        String execId = root.path("data").path("executionId").asText();
        assertFalse(execId.isBlank());

        // Give the simulated job a moment to emit file generation events
        Thread.sleep(700);

        mockMvc.perform(get("/api/java/jobs/" + execId + "/progress"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.generation.totalFiles").value(3))
                .andExpect(jsonPath("$.overallPercent").isNumber());

        mockMvc.perform(get("/api/java/jobs/" + execId + "/progress/manifest"))
                .andExpect(status().isOk())
                .andExpect(content().contentTypeCompatibleWith("text/csv"));

        mockMvc.perform(get("/api/dashboard/summary"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.activeJavaJobs").isArray());

        // Cleanly stop so no lingering background threads remain
        mockMvc.perform(post("/api/java/jobs/" + execId + "/stop"))
                .andExpect(status().isOk());
    }
}
