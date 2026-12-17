import type {
  ActionResponse,
  AuthUser,
  ChargeException,
  CoreParameter,
  CronValidationResult,
  DashboardSummary,
  DbProcess,
  FeeAccountClass,
  JavaJobCatalogItem,
  JavaJobExecution,
  JobProgress,
  QuartzSchedulerStatus,
  RunLog,
  SchedulerJob,
  SchedulerRunDetail,
  StartJavaJobRequest,
  TemplateDetail,
  TrnLimitParam,
} from '../types/bovasig';

async function request<T>(url: string, init?: RequestInit): Promise<T> {
  const res = await fetch(url, {
    credentials: 'include',
    headers: {
      'Content-Type': 'application/json',
      ...(init?.headers ?? {}),
    },
    ...init,
  });
  if (!res.ok) {
    let msg = `HTTP ${res.status}`;
    try {
      const body = await res.json();
      msg = body.message || body.error || msg;
    } catch {
      // ignore
    }
    throw new Error(msg);
  }
  return res.json() as Promise<T>;
}

export const api = {
  // Auth
  me: () => request<AuthUser>('/api/auth/me'),
  login: (username: string, password: string) =>
    request<AuthUser>('/api/auth/login', {
      method: 'POST',
      body: JSON.stringify({ username, password }),
    }),
  logout: () => request<ActionResponse>('/api/auth/logout', { method: 'POST' }),

  // Dashboard
  dashboardSummary: () => request<DashboardSummary>('/api/dashboard/summary'),

  // DB Processes & Scheduler
  listProcesses: (params?: { prType?: string; prStatus?: string; search?: string }) => {
    const q = new URLSearchParams();
    if (params?.prType) q.set('prType', params.prType);
    if (params?.prStatus) q.set('prStatus', params.prStatus);
    if (params?.search) q.set('search', params.search);
    const qs = q.toString();
    return request<DbProcess[]>(`/api/db/processes${qs ? `?${qs}` : ''}`);
  },
  getProcessLogs: (prId: number) => request<RunLog[]>(`/api/db/processes/${prId}/logs`),
  getOnlineLogs: () => request<RunLog[]>('/api/db/logs/online'),
  createManualProcess: (payload: {
    prType: number;
    bankDate?: string;
    reason?: string;
    branch?: string;
    runType?: string;
    contAdhoc?: string;
  }) =>
    request<ActionResponse>('/api/db/processes/manual', {
      method: 'POST',
      body: JSON.stringify(payload),
    }),
  stopDbProcess: (prId: number) =>
    request<ActionResponse>(`/api/db/processes/${prId}/stop`, { method: 'POST' }),
  rerunDbProcess: (prId: number) =>
    request<ActionResponse>(`/api/db/processes/${prId}/rerun`, { method: 'POST' }),
  restartDbProcess: (prId: number) =>
    request<ActionResponse>(`/api/db/processes/${prId}/restart`, { method: 'POST' }),

  listSchedulerJobs: () => request<SchedulerJob[]>('/api/db/scheduler/jobs'),
  getSchedulerHistory: (jobName: string) =>
    request<SchedulerRunDetail[]>(`/api/db/scheduler/jobs/${encodeURIComponent(jobName)}/history`),
  runSchedulerJob: (jobName: string) =>
    request<ActionResponse>(`/api/db/scheduler/jobs/${encodeURIComponent(jobName)}/run`, { method: 'POST' }),
  stopSchedulerJob: (jobName: string, force = false) =>
    request<ActionResponse>(
      `/api/db/scheduler/jobs/${encodeURIComponent(jobName)}/stop?force=${force}`,
      { method: 'POST' }
    ),
  restartSchedulerJob: (jobName: string, force = false) =>
    request<ActionResponse>(
      `/api/db/scheduler/jobs/${encodeURIComponent(jobName)}/restart?force=${force}`,
      { method: 'POST' }
    ),
  toggleSchedulerJob: (jobName: string, enable: boolean) =>
    request<ActionResponse>(
      `/api/db/scheduler/jobs/${encodeURIComponent(jobName)}/${enable ? 'enable' : 'disable'}`,
      { method: 'POST' }
    ),

  // Java Jobs
  getJavaCatalog: () => request<JavaJobCatalogItem[]>('/api/java/catalog'),
  listJavaJobs: () => request<JavaJobExecution[]>('/api/java/jobs'),
  listHostJavaProcesses: () => request<JavaJobExecution[]>('/api/java/host-processes'),
  startJavaJob: (payload: StartJavaJobRequest) =>
    request<ActionResponse<JavaJobExecution>>('/api/java/jobs/start', {
      method: 'POST',
      body: JSON.stringify(payload),
    }),
  stopJavaJob: (executionId: string, force = false, stopDbProcess = false) =>
    request<ActionResponse>(
      `/api/java/jobs/${encodeURIComponent(executionId)}/stop?force=${force}&stopDbProcess=${stopDbProcess}`,
      { method: 'POST' }
    ),
  restartJavaJob: (executionId: string, force = false) =>
    request<ActionResponse<JavaJobExecution>>(
      `/api/java/jobs/${encodeURIComponent(executionId)}/restart?force=${force}`,
      { method: 'POST' }
    ),
  stopHostJavaProcess: (pid: number, force = false) =>
    request<ActionResponse>(`/api/java/host-processes/${pid}/stop?force=${force}`, { method: 'POST' }),
  getJavaJobLogs: (executionId: string) =>
    request<string[]>(`/api/java/jobs/${encodeURIComponent(executionId)}/logs`),
  getJavaJobProgress: (executionId: string) =>
    request<JobProgress>(`/api/java/jobs/${encodeURIComponent(executionId)}/progress`),
  getJavaJobManifestUrl: (executionId: string) =>
    `/api/java/jobs/${encodeURIComponent(executionId)}/progress/manifest`,

  // Quartz Scheduler (Cron Replacement)
  getQuartzStatus: () => request<QuartzSchedulerStatus>('/api/quartz/status'),
  validateCron: (expression: string) =>
    request<CronValidationResult>(`/api/quartz/validate-cron?expression=${encodeURIComponent(expression)}`),
  triggerQuartzJob: (jobName: string) =>
    request<ActionResponse>(`/api/quartz/jobs/${encodeURIComponent(jobName)}/trigger`, { method: 'POST' }),
  stopQuartzJob: (jobName: string, force = false) =>
    request<ActionResponse>(`/api/quartz/jobs/${encodeURIComponent(jobName)}/stop?force=${force}`, {
      method: 'POST',
    }),
  restartQuartzJob: (jobName: string, force = false) =>
    request<ActionResponse>(`/api/quartz/jobs/${encodeURIComponent(jobName)}/restart?force=${force}`, {
      method: 'POST',
    }),
  pauseQuartzJob: (jobName: string) =>
    request<ActionResponse>(`/api/quartz/jobs/${encodeURIComponent(jobName)}/pause`, { method: 'POST' }),
  resumeQuartzJob: (jobName: string) =>
    request<ActionResponse>(`/api/quartz/jobs/${encodeURIComponent(jobName)}/resume`, { method: 'POST' }),
  resumeAllQuartzJobs: () =>
    request<ActionResponse>('/api/quartz/jobs/resume-all', { method: 'POST' }),
  pauseAllQuartzJobs: () =>
    request<ActionResponse>('/api/quartz/jobs/pause-all', { method: 'POST' }),
  rescheduleQuartzJob: (
    jobName: string,
    payload: {
      cronExpression: string;
      environment?: string;
      mode?: string;
      highMemory?: boolean;
      blockDuringEod?: boolean;
      autoRunEnabled?: boolean;
    }
  ) =>
    request<ActionResponse>(`/api/quartz/jobs/${encodeURIComponent(jobName)}/schedule`, {
      method: 'PUT',
      body: JSON.stringify(payload),
    }),
  createQuartzJob: (payload: {
    jobName: string;
    jobKey: string;
    cronExpression: string;
    environment: string;
    mode?: string | null;
    highMemory: boolean;
    blockDuringEod: boolean;
    startPaused: boolean;
  }) =>
    request<ActionResponse>('/api/quartz/jobs', {
      method: 'POST',
      body: JSON.stringify(payload),
    }),
  deleteQuartzJob: (jobName: string) =>
    request<ActionResponse>(`/api/quartz/jobs/${encodeURIComponent(jobName)}`, { method: 'DELETE' }),
  setQuartzStandby: (standby: boolean) =>
    request<ActionResponse>(`/api/quartz/${standby ? 'standby' : 'start'}`, { method: 'POST' }),

  // Parameters
  listCoreParams: (search = '') =>
    request<CoreParameter[]>(`/api/params/core${search ? `?search=${encodeURIComponent(search)}` : ''}`),
  createCoreParam: (dto: CoreParameter) =>
    request<ActionResponse>('/api/params/core', { method: 'POST', body: JSON.stringify(dto) }),
  updateCoreParam: (pk: number, dto: CoreParameter) =>
    request<ActionResponse>(`/api/params/core/${pk}`, { method: 'PUT', body: JSON.stringify(dto) }),
  deleteCoreParam: (pk: number, prNume: string) =>
    request<ActionResponse>(`/api/params/core/${pk}?prNume=${encodeURIComponent(prNume)}`, { method: 'DELETE' }),

  listTrnLimits: (search = '') =>
    request<TrnLimitParam[]>(`/api/params/trn-limits${search ? `?search=${encodeURIComponent(search)}` : ''}`),
  createTrnLimit: (dto: TrnLimitParam) =>
    request<ActionResponse>('/api/params/trn-limits', { method: 'POST', body: JSON.stringify(dto) }),
  updateTrnLimit: (id: number, dto: TrnLimitParam) =>
    request<ActionResponse>(`/api/params/trn-limits/${id}`, { method: 'PUT', body: JSON.stringify(dto) }),
  deactivateTrnLimit: (id: number) =>
    request<ActionResponse>(`/api/params/trn-limits/${id}`, { method: 'DELETE' }),

  listTemplates: (search = '') =>
    request<TemplateDetail[]>(`/api/params/templates${search ? `?search=${encodeURIComponent(search)}` : ''}`),
  listTemplateOptions: () => request<string[]>('/api/params/template-options'),
  createTemplate: (dto: TemplateDetail) =>
    request<ActionResponse>('/api/params/templates', { method: 'POST', body: JSON.stringify(dto) }),
  updateTemplate: (id: number, dto: TemplateDetail) =>
    request<ActionResponse>(`/api/params/templates/${id}`, { method: 'PUT', body: JSON.stringify(dto) }),
  deactivateTemplate: (id: number, trnCode: string, templateDescription: string) =>
    request<ActionResponse>(
      `/api/params/templates/${id}?trnCode=${encodeURIComponent(trnCode)}&templateDescription=${encodeURIComponent(templateDescription)}`,
      { method: 'DELETE' }
    ),

  listFeeClasses: (search = '') =>
    request<FeeAccountClass[]>(`/api/params/fee-classes${search ? `?search=${encodeURIComponent(search)}` : ''}`),
  createFeeClass: (dto: FeeAccountClass) =>
    request<ActionResponse>('/api/params/fee-classes', { method: 'POST', body: JSON.stringify(dto) }),
  updateFeeClass: (id: number, dto: FeeAccountClass) =>
    request<ActionResponse>(`/api/params/fee-classes/${id}`, { method: 'PUT', body: JSON.stringify(dto) }),
  deactivateFeeClass: (id: number, accountClass: string, description: string) =>
    request<ActionResponse>(
      `/api/params/fee-classes/${id}?accountClass=${encodeURIComponent(accountClass)}&description=${encodeURIComponent(description)}`,
      { method: 'DELETE' }
    ),

  listChargeExceptions: (search = '') =>
    request<ChargeException[]>(
      `/api/params/charge-exceptions${search ? `?search=${encodeURIComponent(search)}` : ''}`
    ),
  createChargeException: (dto: ChargeException) =>
    request<ActionResponse>('/api/params/charge-exceptions', { method: 'POST', body: JSON.stringify(dto) }),
  updateChargeException: (accountClass: string, dto: ChargeException) =>
    request<ActionResponse>(`/api/params/charge-exceptions/${encodeURIComponent(accountClass)}`, {
      method: 'PUT',
      body: JSON.stringify(dto),
    }),
  deleteChargeException: (accountClass: string, description: string, acClassType: string) =>
    request<ActionResponse>(
      `/api/params/charge-exceptions/${encodeURIComponent(accountClass)}?description=${encodeURIComponent(description)}&acClassType=${encodeURIComponent(acClassType)}`,
      { method: 'DELETE' }
    ),
};
