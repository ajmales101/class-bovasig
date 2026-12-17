package com.bov.bovasig.ui.repository;

import com.bov.bovasig.ui.model.*;

import java.util.List;
import java.util.Map;

public interface BovasigDbRepository {

    String getDataSourceMode();

    Map<String, String> getBankingDates();

    // --- BV_PROCESSES & BV_RUN_LOG ---
    List<DbProcessDto> listProcesses(Integer prType, Integer prStatus, String search, int limit);

    List<RunLogDto> getProcessLogs(long processId, int limit);

    List<RunLogDto> getRecentErrorLogs(int limit);

    List<RunLogDto> getRecentOnlineLogs(int limit);

    ActionResponseDto createManualProcess(ManualProcessRequest request, String username);

    ActionResponseDto stopDbProcess(long processId, String username);

    ActionResponseDto rerunDbProcess(long processId, String username);

    ActionResponseDto restartDbProcess(long processId, String username);

    // --- Oracle DBMS_SCHEDULER Jobs ---
    List<SchedulerJobDto> listSchedulerJobs();

    List<SchedulerRunDetailDto> getSchedulerJobHistory(String jobName, int limit);

    ActionResponseDto runSchedulerJob(String jobName, String username);

    ActionResponseDto stopSchedulerJob(String jobName, boolean force, String username);

    ActionResponseDto restartSchedulerJob(String jobName, boolean force, String username);

    ActionResponseDto setSchedulerJobEnabled(String jobName, boolean enabled, String username);

    // --- Parameters (BV_PARAMETRII & ACTUALIZARI-managed tables) ---
    List<ParameterDto> listParameters(String search);

    ActionResponseDto saveParameter(ParameterDto dto, String cmd, String username);

    List<TrnLimitParamDto> listTrnLimitParams(String search);

    ActionResponseDto saveTrnLimitParam(TrnLimitParamDto dto, String cmd, String username);

    List<TemplateDetailDto> listTemplateDetails(String search);

    List<String> listTemplateDescriptions();

    ActionResponseDto saveTemplateDetail(TemplateDetailDto dto, String cmd, String username);

    List<FeeAccountClassDto> listFeeAccountClasses(String search);

    ActionResponseDto saveFeeAccountClass(FeeAccountClassDto dto, String cmd, String username);

    List<ChargeExceptionDto> listChargeExceptions(String search);

    ActionResponseDto saveChargeException(ChargeExceptionDto dto, String cmd, String username);
}
