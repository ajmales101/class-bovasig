export interface AuthUser {
  authenticated: boolean;
  username: string | null;
  displayName: string | null;
  roles: string[];
  activeProfile: string;
  environment: string;
}

export interface ActionResponse<T = unknown> {
  success: boolean;
  message: string;
  data?: T;
}

export interface DbProcess {
  prId: number;
  prType: number;
  prTypeName: string;
  prStatus: number;
  prStatusLabel: string;
  prBankDate: string | null;
  prErrors: number;
  prStarted: string | null;
  prEnded: string | null;
  prDateCreated: string | null;
  prCreatedBy: string | null;
  prContAdhoc: string | null;
  prReason: string | null;
  prBranch: string | null;
  prRunType: string | null;
  prEoyStartDt: string | null;
  prEoyEndDt: string | null;
}

export interface RunLog {
  lgId: number;
  lgProces: number | null;
  lgType: number;
  lgTypeLabel: string;
  lgProgram: string | null;
  lgBankDate: string | null;
  lgDesc: string | null;
  lgDateCreated: string | null;
  lgCreatedBy: string | null;
  lgRunType: string | null;
  lgCont: string | null;
}

export interface SchedulerJob {
  jobName: string;
  jobType: string | null;
  jobAction: string | null;
  enabled: boolean;
  state: string | null;
  running: boolean;
  repeatInterval: string | null;
  lastStartDate: string | null;
  lastRunDuration: string | null;
  nextRunDate: string | null;
  runCount: number;
  failureCount: number;
  comments: string | null;
  runningSessionId: number | null;
  runningElapsedTime: string | null;
}

export interface SchedulerRunDetail {
  logId: number;
  jobName: string;
  status: string;
  logDate: string | null;
  actualStartDate: string | null;
  runDuration: string | null;
  errorNum: number | null;
  additionalInfo: string | null;
}

export interface DashboardSummary {
  environment: string;
  dataSourceMode: string;
  bankingDate: string;
  prevWorkingDay: string;
  nextWorkingDay: string;
  runningDbProcesses: number;
  readyDbProcesses: number;
  erroredDbProcessesToday: number;
  runningSchedulerJobs: number;
  totalSchedulerJobs: number;
  runningJavaJobs: number;
  externalHostJavaProcesses: number;
  activeQuartzSchedules: number;
  totalQuartzSchedules: number;
  quartzInStandby: boolean;
  activeProcesses: DbProcess[];
  recentErrors: RunLog[];
  activeJavaJobs: JavaJobExecution[];
}

export interface JavaJobCatalogItem {
  key: string;
  displayName: string;
  mainClass: string;
  prType: number | null;
  category: string;
  description: string;
  supportsMode: boolean;
  availableModes: string[];
  supportsProcessId: boolean;
  highMemoryDefault: boolean;
  notes: string;
}

export interface PhaseProgress {
  status: string;
  completedFiles: number;
  totalFiles: number;
  failedFiles: number;
  percent: number;
  currentFile: string | null;
  currentDirectory: string | null;
  startedAt: string | null;
  endedAt: string | null;
  durationMs: number;
  bytesWritten: number;
  recordsProcessed: number;
}

export interface FileProgressItem {
  sequence: number;
  phase: string;
  fileName: string;
  directory: string | null;
  category: string | null;
  accountNumber: string | null;
  targetBatch: string | null;
  status: string;
  records: number | null;
  bytes: number | null;
  startedAt: string | null;
  completedAt: string | null;
  durationMs: number | null;
  error: string | null;
}

export interface ConcatBatch {
  batchFileName: string;
  directory: string | null;
  category: string | null;
  prefix: string | null;
  status: string;
  processedInBatch: number;
  expectedInBatch: number;
  percent: number;
  bytes: number;
  startedAt: string | null;
  completedAt: string | null;
  durationMs: number;
  recentSourceFiles: string[];
}

export interface CategoryProgress {
  category: string;
  status: string;
  completedFiles: number;
  totalFiles: number;
  percent: number;
  batchesCompleted: number;
  totalBatches: number;
}

export interface JobProgress {
  currentPhase: string;
  activeSubJob: string | null;
  statusMessage: string | null;
  overallPercent: number;
  currentFile: string | null;
  currentDirectory: string | null;
  currentCategory: string | null;
  currentTargetBatch: string | null;
  filesPerSecond: number;
  estimatedRemainingSeconds: number | null;
  elapsedMs: number;
  totalBytesWritten: number;
  totalBatchesCreated: number;
  expectsConcatenation: boolean;
  generation: PhaseProgress;
  concatenation: PhaseProgress;
  categoryBreakdown: CategoryProgress[];
  concatBatches: ConcatBatch[];
  recentFiles: FileProgressItem[];
  updatedAtEpochMs: number;
}

export interface JavaJobExecution {
  executionId: string;
  jobKey: string;
  displayName: string;
  mainClass: string;
  environment: string;
  mode: string | null;
  processId: number | null;
  command: string[];
  pid: number | null;
  status: string;
  exitCode: number | null;
  startedAt: string;
  endedAt: string | null;
  triggeredBy: string;
  highMemory: boolean;
  externalProcess: boolean;
  logLineCount: number;
  progress: JobProgress | null;
}

export interface StartJavaJobRequest {
  jobKey: string;
  environment: string;
  mode?: string | null;
  processId?: number | null;
  highMemory: boolean;
  createManualDbProcess: boolean;
  bankDate?: string | null;
  branch?: string | null;
  adhocAccount?: string | null;
  reason?: string | null;
}

export interface CoreParameter {
  prParPk: number | null;
  prId: number | null;
  prNume: string;
  prValoare1Ro: string | null;
  prValoare2Ro: string | null;
  prValoare3Ro: string | null;
  prValoare1En: string | null;
  prValoare2En: string | null;
  prValoare3En: string | null;
  prCreatDe?: string | null;
  prCreatLa?: string | null;
  prVerificatDe?: string | null;
  prVerificatLa?: string | null;
  prDataI?: string | null;
}

export interface TrnLimitParam {
  id: number | null;
  accountClass: string;
  stmtTrnnoLimit: number | null;
  dayInMonth: number | null;
  stmtFreq: string | null;
  description: string | null;
  status: number | null;
  startDate?: string | null;
  endDate?: string | null;
  createdBy?: string | null;
  dateCreated?: string | null;
  modifiedBy?: string | null;
  dateModified?: string | null;
}

export interface TemplateDetail {
  tmpldetId: number | null;
  tmpldetTrnCode: string;
  tmpldetTemplateId: number | null;
  templateDescription: string;
  tmpldetStatus: string | null;
  tmpldetStartDate?: string | null;
  tmpldetEndDate?: string | null;
  tmpldetCreatedBy?: string | null;
  tmpldetDateCreated?: string | null;
  tmpldetUpdatedBy?: string | null;
  tmpldetDateUpdated?: string | null;
  likeModule?: string | null;
  notLikeModule?: string | null;
  tmplDbCr?: string | null;
  transferType?: string | null;
}

export interface FeeAccountClass {
  id: number | null;
  accountClass: string;
  description: string;
  status: number | null;
  startDate?: string | null;
  endDate?: string | null;
  createdBy?: string | null;
  dateCreated?: string | null;
  modifiedBy?: string | null;
  dateModified?: string | null;
}

export interface ChargeException {
  accountClass: string;
  description: string;
  acClassType: string;
  createdBy?: string | null;
  dateCreated?: string | null;
}

export interface QuartzJob {
  jobName: string;
  jobGroup: string;
  displayName: string;
  jobKey: string;
  mainClass: string;
  environment: string;
  mode: string | null;
  highMemory: boolean;
  blockDuringEod: boolean;
  replacesCronScript: string;
  cronExpression: string;
  triggerState: string;
  running: boolean;
  activeExecutionId: string | null;
  activePid: number | null;
  previousFireTime: string | null;
  nextFireTime: string | null;
  lastStatus: string;
  lastMessage: string;
  lastRunAt: string | null;
  runCount: number;
  skipCount: number;
  failureCount: number;
  activeProgress: JobProgress | null;
}

export interface QuartzSchedulerStatus {
  schedulerName: string;
  started: boolean;
  inStandbyMode: boolean;
  autoStartOnBoot: boolean;
  eodMutexActive: boolean;
  activeEodExecutionId: string | null;
  runningQuartzJobs: number;
  totalQuartzJobs: number;
  jobs: QuartzJob[];
}

export interface CronValidationResult {
  valid: boolean;
  error?: string;
  nextFireTimes: string[];
}
