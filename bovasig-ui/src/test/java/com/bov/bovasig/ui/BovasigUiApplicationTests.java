package com.bov.bovasig.ui;

import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.autoconfigure.web.servlet.AutoConfigureMockMvc;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.http.MediaType;
import org.springframework.security.test.context.support.WithMockUser;
import org.springframework.test.web.servlet.MockMvc;

import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.*;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.*;

@SpringBootTest
@AutoConfigureMockMvc
class BovasigUiApplicationTests {

    @Autowired
    private MockMvc mockMvc;

    @Test
    void unauthenticatedApiCallsReturn401() throws Exception {
        mockMvc.perform(get("/api/dashboard/summary"))
                .andExpect(status().isUnauthorized());
    }

    @Test
    @WithMockUser(username = "viewer", roles = {"VIEWER"})
    void viewerCanReadDashboardAndProcessesButCannotEditParamsOrStartJobs() throws Exception {
        mockMvc.perform(get("/api/dashboard/summary"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.dataSourceMode").value("MOCK"));

        mockMvc.perform(get("/api/db/processes"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$[0].prId").exists());

        mockMvc.perform(post("/api/java/jobs/start")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"jobKey\":\"xml-bov\",\"environment\":\"GSIT\",\"mode\":\"batch\"}"))
                .andExpect(status().isForbidden());

        mockMvc.perform(post("/api/params/core")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"prNume\":\"TEST_PARAM\",\"prValoare1En\":\"VAL\"}"))
                .andExpect(status().isForbidden());
    }

    @Test
    @WithMockUser(username = "operator", roles = {"OPERATOR", "VIEWER"})
    void operatorCanStartAndStopJobsButCannotEditParameters() throws Exception {
        mockMvc.perform(post("/api/db/scheduler/jobs/IS_EOD_JOB/run"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.success").value(true));

        mockMvc.perform(post("/api/db/scheduler/jobs/IS_EOD_JOB/stop"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.success").value(true));

        mockMvc.perform(post("/api/params/core")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"prNume\":\"TEST_PARAM\",\"prValoare1En\":\"VAL\"}"))
                .andExpect(status().isForbidden());
    }

    @Test
    @WithMockUser(username = "admin", roles = {"ADMIN", "OPERATOR", "VIEWER"})
    void adminCanManageAllFiveParameterTables() throws Exception {
        mockMvc.perform(post("/api/params/core")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"prNume\":\"UI_SMOKE_PARAM\",\"prValoare1En\":\"ENABLED\"}"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.success").value(true));

        mockMvc.perform(get("/api/params/core?search=UI_SMOKE_PARAM"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$[0].prNume").value("UI_SMOKE_PARAM"));

        mockMvc.perform(get("/api/params/trn-limits")).andExpect(status().isOk());
        mockMvc.perform(get("/api/params/templates")).andExpect(status().isOk());
        mockMvc.perform(get("/api/params/fee-classes")).andExpect(status().isOk());
        mockMvc.perform(get("/api/params/charge-exceptions")).andExpect(status().isOk());
    }

    @Test
    @WithMockUser(username = "admin", roles = {"ADMIN", "OPERATOR", "VIEWER"})
    void quartzCronReplacementJobsAreRegisteredAndControllable() throws Exception {
        mockMvc.perform(get("/api/quartz/status"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.totalQuartzJobs").value(4))
                .andExpect(jsonPath("$.jobs[0].jobName").value("EOD_PROCESS_HANDLER_JOB"));

        mockMvc.perform(get("/api/quartz/validate-cron?expression=0 */5 * * * ?"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.valid").value(true));

        mockMvc.perform(put("/api/quartz/jobs/EOD_PROCESS_HANDLER_JOB/schedule")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"cronExpression\":\"0 */5 * * * ?\",\"environment\":\"GSIT\"}"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.success").value(true));

        mockMvc.perform(post("/api/quartz/jobs/EOD_PROCESS_HANDLER_JOB/resume"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.success").value(true));

        mockMvc.perform(post("/api/quartz/jobs/EOD_PROCESS_HANDLER_JOB/pause"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.success").value(true));

        mockMvc.perform(post("/api/db/scheduler/jobs/IS_EOD_JOB/restart"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.success").value(true));

        mockMvc.perform(post("/api/db/processes/90417/restart"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.success").value(true));
    }
}
