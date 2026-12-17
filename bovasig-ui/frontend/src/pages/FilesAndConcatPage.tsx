import { useEffect, useMemo, useState } from 'react';
import { useMutation, useQuery, useQueryClient } from '@tanstack/react-query';
import {
  Activity,
  CheckCircle2,
  ChevronDown,
  ChevronRight,
  Clock,
  Download,
  FileCode2,
  Files,
  FolderOpen,
  Gauge,
  HardDrive,
  Layers,
  Loader2,
  Play,
  Search,
  Square,
  Terminal,
  X,
  XCircle,
} from 'lucide-react';
import { api } from '../api/client';
import {
  formatBytes,
  formatDuration,
  formatEta,
  JobProgressDrawer,
  phaseDisplayName,
  type InspectableJob,
} from '../components/JobProgressDrawer';
import { StatusBadge } from '../components/StatusBadge';
import type { ConcatBatch, FileProgressItem, JavaJobExecution, JobProgress } from '../types/bovasig';

interface FilesAndConcatPageProps {
  canOperate: boolean;
  defaultEnv: string;
  refetchInterval: number | false;
  initialExecId?: string | null;
  onClearInitialExecId?: () => void;
}

const QUICK_BATCH_JOBS = [
  { key: 'xml-bov', label: 'CASA Batch (XmlBOV)', mode: 'batch' },
  { key: 'loan-statements', label: 'Loan Batch', mode: 'batch' },
  { key: 'fee-reports', label: 'SOF Batch', mode: 'batch' },
  { key: 'vat-invoicing', label: 'VAT Batch', mode: null },
];

export function FilesAndConcatPage({
  canOperate,
  defaultEnv,
  refetchInterval,
  initialExecId,
  onClearInitialExecId,
}: FilesAndConcatPageProps) {
  const qc = useQueryClient();
  const [banner, setBanner] = useState<{ ok: boolean; msg: string } | null>(null);
  const [selectedExecId, setSelectedExecId] = useState<string | null>(initialExecId ?? null);
  const [liveProgress, setLiveProgress] = useState<JobProgress | null>(null);
  const [liveStatus, setLiveStatus] = useState<string | null>(null);

  // Filters & UI state
  const [phaseFilter, setPhaseFilter] = useState<'ALL' | 'GENERATION' | 'CONCATENATION'>('ALL');
  const [statusFilter, setStatusFilter] = useState<'ALL' | 'PROCESSING' | 'COMPLETED' | 'FAILED'>('ALL');
  const [fileSearch, setFileSearch] = useState('');
  const [expandedBatches, setExpandedBatches] = useState<Record<string, boolean>>({});
  const [consoleJob, setConsoleJob] = useState<InspectableJob | null>(null);

  const jobsQuery = useQuery({
    queryKey: ['java-jobs'],
    queryFn: api.listJavaJobs,
    refetchInterval,
  });

  const jobs: JavaJobExecution[] = jobsQuery.data ?? [];

  // Apply initialExecId if navigated from Dashboard
  useEffect(() => {
    if (initialExecId) {
      setSelectedExecId(initialExecId);
      onClearInitialExecId?.();
    }
  }, [initialExecId, onClearInitialExecId]);

  // Auto-select the active running job (or latest job) if nothing selected
  useEffect(() => {
    if (jobs.length === 0) return;
    if (selectedExecId && jobs.some((j) => j.executionId === selectedExecId)) return;
    const running = jobs.find((j) => j.status === 'RUNNING');
    setSelectedExecId((running ?? jobs[0]).executionId);
  }, [jobs, selectedExecId]);

  const selectedJob = useMemo(
    () => jobs.find((j) => j.executionId === selectedExecId) ?? null,
    [jobs, selectedExecId]
  );

  // Subscribe to SSE for selected job
  useEffect(() => {
    if (!selectedExecId) {
      setLiveProgress(null);
      setLiveStatus(null);
      return;
    }
    setLiveProgress(null);
    setLiveStatus(null);
    setExpandedBatches({});

    api.getJavaJobProgress(selectedExecId).then(setLiveProgress).catch(() => {});

    const es = new EventSource(`/api/java/jobs/${encodeURIComponent(selectedExecId)}/stream`, {
      withCredentials: true,
    });
    es.addEventListener('progress', (evt) => {
      try {
        setLiveProgress(JSON.parse((evt as MessageEvent).data) as JobProgress);
      } catch {
        // ignore
      }
    });
    es.addEventListener('status', (evt) => {
      const st = (evt as MessageEvent).data;
      if (st) setLiveStatus(st);
      api.getJavaJobProgress(selectedExecId).then(setLiveProgress).catch(() => {});
      qc.invalidateQueries({ queryKey: ['java-jobs'] });
      qc.invalidateQueries({ queryKey: ['dashboard-summary'] });
      es.close();
    });
    es.onerror = () => es.close();
    return () => es.close();
  }, [selectedExecId, qc]);

  const quickStartMut = useMutation({
    mutationFn: (cfg: { key: string; mode: string | null }) =>
      api.startJavaJob({
        jobKey: cfg.key,
        environment: defaultEnv || 'GSIT',
        mode: cfg.mode,
        processId: null,
        highMemory: false,
        createManualDbProcess: false,
      }),
    onSuccess: (res) => {
      setBanner({ ok: res.success, msg: res.message });
      if (res.success) {
        qc.invalidateQueries({ queryKey: ['java-jobs'] });
        qc.invalidateQueries({ queryKey: ['dashboard-summary'] });
        if (res.data?.executionId) {
          setSelectedExecId(res.data.executionId);
        }
      }
    },
    onError: (err) => setBanner({ ok: false, msg: err instanceof Error ? err.message : 'Start failed' }),
  });

  const stopMut = useMutation({
    mutationFn: (execId: string) => api.stopJavaJob(execId, false, true),
    onSuccess: (res) => {
      setBanner({ ok: res.success, msg: res.message });
      qc.invalidateQueries({ queryKey: ['java-jobs'] });
      qc.invalidateQueries({ queryKey: ['dashboard-summary'] });
    },
    onError: (err) => setBanner({ ok: false, msg: err instanceof Error ? err.message : 'Stop failed' }),
  });

  const progress = liveProgress ?? selectedJob?.progress ?? null;
  const effectiveStatus = liveStatus ?? selectedJob?.status ?? 'RUNNING';
  const isRunning = effectiveStatus === 'RUNNING';
  const overallPct = progress ? Math.min(100, Math.max(0, progress.overallPercent)) : isRunning ? 0 : 100;
  const gen = progress?.generation;
  const concat = progress?.concatenation;

  const filteredFiles = useMemo<FileProgressItem[]>(() => {
    const items = progress?.recentFiles ?? [];
    const q = fileSearch.trim().toLowerCase();
    return items.filter((item) => {
      if (phaseFilter !== 'ALL' && item.phase !== phaseFilter) return false;
      if (statusFilter !== 'ALL' && item.status !== statusFilter) return false;
      if (q) {
        const hay = `${item.fileName} ${item.accountNumber ?? ''} ${item.targetBatch ?? ''} ${item.directory ?? ''} ${item.category ?? ''}`.toLowerCase();
        if (!hay.includes(q)) return false;
      }
      return true;
    });
  }, [progress?.recentFiles, phaseFilter, statusFilter, fileSearch]);

  const toggleBatch = (name: string) =>
    setExpandedBatches((prev) => ({ ...prev, [name]: !prev[name] }));

  const renderPhaseIcon = (status: string) => {
    if (status === 'COMPLETED') return <CheckCircle2 className="h-4 w-4 text-emerald-500" />;
    if (status === 'RUNNING') return <Loader2 className="h-4 w-4 animate-spin text-indigo-500" />;
    if (status === 'FAILED') return <XCircle className="h-4 w-4 text-rose-500" />;
    return <div className="h-3.5 w-3.5 rounded-full border-2 border-slate-300" />;
  };

  const renderBatchStatusBadge = (batch: ConcatBatch) => {
    if (batch.status === 'BUILDING') {
      return (
        <span className="inline-flex items-center gap-1 rounded-full border border-indigo-200 bg-indigo-50 px-2 py-0.5 text-[10px] font-semibold text-indigo-700">
          <Loader2 className="h-2.5 w-2.5 animate-spin" />
          Building
        </span>
      );
    }
    if (batch.status === 'COMPLETED') {
      return (
        <span className="inline-flex items-center gap-1 rounded-full border border-emerald-200 bg-emerald-50 px-2 py-0.5 text-[10px] font-semibold text-emerald-700">
          <CheckCircle2 className="h-2.5 w-2.5" />
          Completed
        </span>
      );
    }
    return (
      <span className="inline-flex items-center gap-1 rounded-full border border-slate-200 bg-slate-100 px-2 py-0.5 text-[10px] font-semibold text-slate-600">
        {batch.status === 'EMPTY_SKIPPED' ? 'Empty (Skipped)' : batch.status}
      </span>
    );
  };

  const renderFileStatusBadge = (item: FileProgressItem) => {
    if (item.status === 'PROCESSING') {
      return (
        <span className="inline-flex items-center gap-1 rounded-full border border-indigo-200 bg-indigo-50 px-2 py-0.5 text-[10px] font-semibold text-indigo-700">
          <Loader2 className="h-2.5 w-2.5 animate-spin" />
          {item.phase === 'CONCATENATION' ? 'Merging' : 'Generating'}
        </span>
      );
    }
    if (item.status === 'COMPLETED') {
      return (
        <span className="inline-flex items-center gap-1 rounded-full border border-emerald-200 bg-emerald-50 px-2 py-0.5 text-[10px] font-semibold text-emerald-700">
          <CheckCircle2 className="h-2.5 w-2.5" />
          Completed
        </span>
      );
    }
    return (
      <span className="inline-flex items-center gap-1 rounded-full border border-rose-200 bg-rose-50 px-2 py-0.5 text-[10px] font-semibold text-rose-700">
        <XCircle className="h-2.5 w-2.5" />
        {item.status}
      </span>
    );
  };

  return (
    <div className="space-y-6">
      {/* Page Header */}
      <div className="flex flex-wrap items-start justify-between gap-4">
        <div>
          <h1 className="text-xl font-bold text-slate-900">File Generation &amp; Concatenation Monitor</h1>
          <p className="text-sm text-slate-500">
            Real-time view of the active file being generated, <span className="font-mono">FOREIGN</span> /{' '}
            <span className="font-mono">LOCAL</span> concatenation progress, output batch files, and completion %.
          </p>
        </div>

        {canOperate && (
          <div className="flex flex-wrap items-center gap-2">
            {QUICK_BATCH_JOBS.map((cfg) => (
              <button
                key={cfg.key}
                onClick={() => quickStartMut.mutate({ key: cfg.key, mode: cfg.mode })}
                disabled={quickStartMut.isPending}
                className="inline-flex items-center gap-1.5 rounded-lg border border-indigo-200 bg-indigo-50 px-3 py-2 text-xs font-semibold text-indigo-700 hover:bg-indigo-100 disabled:opacity-50"
              >
                <Play className="h-3.5 w-3.5" />
                {cfg.label}
              </button>
            ))}
          </div>
        )}
      </div>

      {banner && (
        <div
          className={`flex items-center justify-between rounded-xl border px-4 py-2.5 text-xs font-medium ${
            banner.ok
              ? 'border-emerald-200 bg-emerald-50 text-emerald-800'
              : 'border-rose-200 bg-rose-50 text-rose-800'
          }`}
        >
          <span>{banner.msg}</span>
          <button onClick={() => setBanner(null)} className="ml-4 opacity-70 hover:opacity-100">
            <X className="h-3.5 w-3.5" />
          </button>
        </div>
      )}

      {/* Execution Selector Bar */}
      {jobs.length > 0 && (
        <div className="rounded-xl border border-slate-200 bg-white p-3 shadow-xs">
          <div className="mb-2 flex items-center justify-between text-[11px] font-semibold uppercase tracking-wider text-slate-500">
            <span>Select Tracked Job Run ({jobs.length})</span>
            <span className="font-normal normal-case text-slate-400">
              Click any run to inspect its live file generation &amp; concatenation status
            </span>
          </div>
          <div className="flex flex-wrap gap-2">
            {jobs.map((j) => {
              const active = j.executionId === selectedExecId;
              const pct = j.progress ? j.progress.overallPercent : j.status === 'COMPLETED' ? 100 : 0;
              return (
                <button
                  key={j.executionId}
                  onClick={() => setSelectedExecId(j.executionId)}
                  className={`flex items-center gap-2 rounded-lg border px-3 py-2 text-left text-xs transition ${
                    active
                      ? 'border-indigo-500 bg-indigo-50 text-indigo-900 shadow-xs ring-1 ring-indigo-500/20'
                      : 'border-slate-200 bg-slate-50/70 text-slate-700 hover:bg-slate-100'
                  }`}
                >
                  {j.status === 'RUNNING' ? (
                    <Loader2 className="h-3.5 w-3.5 animate-spin text-indigo-600 shrink-0" />
                  ) : j.status === 'COMPLETED' ? (
                    <CheckCircle2 className="h-3.5 w-3.5 text-emerald-600 shrink-0" />
                  ) : (
                    <XCircle className="h-3.5 w-3.5 text-rose-500 shrink-0" />
                  )}
                  <div>
                    <div className="font-semibold leading-tight">
                      {j.displayName} {j.mode ? <span className="font-mono text-[10px] opacity-75">({j.mode})</span> : null}
                    </div>
                    <div className="font-mono text-[10px] text-slate-500">
                      {j.executionId} · {phaseDisplayName(j.progress?.currentPhase ?? j.status)} · {pct.toFixed(0)}%
                    </div>
                  </div>
                </button>
              );
            })}
          </div>
        </div>
      )}

      {/* Empty State when no runs exist yet */}
      {!selectedJob ? (
        <div className="rounded-2xl border border-dashed border-slate-300 bg-white p-10 text-center shadow-xs">
          <div className="mx-auto flex h-12 w-12 items-center justify-center rounded-xl bg-indigo-50 text-indigo-600">
            <Layers className="h-6 w-6" />
          </div>
          <h2 className="mt-4 text-base font-bold text-slate-900">No Active File Generation or Concatenation Run Yet</h2>
          <p className="mx-auto mt-1.5 max-w-xl text-xs text-slate-500">
            Launch any batch job below (or from <strong>Java Jobs</strong> / <strong>Scheduled (Quartz)</strong>) to watch
            the exact file currently being generated, live <strong>FOREIGN / LOCAL</strong> concatenation percentages,
            output batch files, merged source files, throughput, and ETA in real time.
          </p>
          {canOperate && (
            <div className="mt-5 flex flex-wrap justify-center gap-2.5">
              {QUICK_BATCH_JOBS.map((cfg) => (
                <button
                  key={cfg.key}
                  onClick={() => quickStartMut.mutate({ key: cfg.key, mode: cfg.mode })}
                  disabled={quickStartMut.isPending}
                  className="inline-flex items-center gap-1.5 rounded-lg bg-indigo-600 px-4 py-2 text-xs font-semibold text-white shadow-xs hover:bg-indigo-500 disabled:opacity-50"
                >
                  <Play className="h-3.5 w-3.5" />
                  Run {cfg.label}
                </button>
              ))}
            </div>
          )}
        </div>
      ) : (
        <div className="space-y-5">
          {/* Active Run Summary & Controls */}
          <div className="rounded-xl border border-slate-200 bg-white p-5 shadow-xs">
            <div className="flex flex-wrap items-center justify-between gap-3">
              <div>
                <div className="flex flex-wrap items-center gap-2.5">
                  <Activity className="h-4 w-4 text-indigo-600" />
                  <h2 className="text-base font-bold text-slate-900">{selectedJob.displayName}</h2>
                  <StatusBadge status={effectiveStatus} />
                  {progress?.activeSubJob && (
                    <span className="rounded bg-indigo-50 px-2 py-0.5 text-[11px] font-semibold text-indigo-700">
                      Sub-job: {progress.activeSubJob}
                    </span>
                  )}
                </div>
                <p className="mt-1 font-mono text-[11px] text-slate-500">
                  Exec {selectedJob.executionId} · PID {selectedJob.pid ?? '-'} · {selectedJob.mainClass} ·{' '}
                  {selectedJob.environment}
                  {selectedJob.mode ? ` (${selectedJob.mode})` : ''}
                  {progress ? ` · Elapsed ${formatDuration(progress.elapsedMs)}` : ''}
                </p>
              </div>
              <div className="flex flex-wrap items-center gap-2">
                <a
                  href={api.getJavaJobManifestUrl(selectedJob.executionId)}
                  download
                  className="inline-flex items-center gap-1.5 rounded-lg border border-slate-200 bg-white px-3 py-1.5 text-xs font-semibold text-slate-700 hover:bg-slate-50"
                >
                  <Download className="h-3.5 w-3.5 text-indigo-600" />
                  Export CSV
                </a>
                <button
                  onClick={() =>
                    setConsoleJob({
                      executionId: selectedJob.executionId,
                      displayName: selectedJob.displayName,
                      mainClass: selectedJob.mainClass,
                      pid: selectedJob.pid,
                      status: effectiveStatus,
                      environment: selectedJob.environment,
                      mode: selectedJob.mode,
                    })
                  }
                  className="inline-flex items-center gap-1.5 rounded-lg border border-slate-200 bg-white px-3 py-1.5 text-xs font-semibold text-slate-700 hover:bg-slate-50"
                >
                  <Terminal className="h-3.5 w-3.5" />
                  Console
                </button>
                {canOperate && isRunning && (
                  <button
                    onClick={() => stopMut.mutate(selectedJob.executionId)}
                    disabled={stopMut.isPending}
                    className="inline-flex items-center gap-1.5 rounded-lg border border-rose-200 bg-rose-50 px-3 py-1.5 text-xs font-semibold text-rose-700 hover:bg-rose-100"
                  >
                    <Square className="h-3.5 w-3.5" />
                    Stop
                  </button>
                )}
              </div>
            </div>

            {/* Overall Bar + 3-Stage Stepper */}
            <div className="mt-4">
              <div className="mb-1.5 flex items-center justify-between text-xs">
                <span className="font-semibold text-slate-700">Overall Pipeline Progress</span>
                <span className="font-mono font-bold text-indigo-700">{overallPct.toFixed(1)}%</span>
              </div>
              <div className="h-2.5 w-full overflow-hidden rounded-full bg-slate-100">
                <div
                  className={`h-full rounded-full transition-all duration-300 ${
                    effectiveStatus === 'FAILED'
                      ? 'bg-rose-500'
                      : effectiveStatus === 'STOPPED'
                      ? 'bg-amber-500'
                      : effectiveStatus === 'COMPLETED'
                      ? 'bg-emerald-500'
                      : progress?.currentPhase === 'CONCATENATION'
                      ? 'bg-violet-600'
                      : 'bg-indigo-600'
                  }`}
                  style={{ width: `${overallPct}%` }}
                />
              </div>

              <div className="mt-4 grid gap-3 sm:grid-cols-3">
                <div
                  className={`rounded-lg border p-3 ${
                    gen?.status === 'RUNNING'
                      ? 'border-indigo-300 bg-indigo-50/50'
                      : gen?.status === 'COMPLETED'
                      ? 'border-emerald-200 bg-emerald-50/40'
                      : 'border-slate-200 bg-slate-50/60'
                  }`}
                >
                  <div className="flex items-center justify-between">
                    <div className="flex items-center gap-1.5 text-xs font-semibold text-slate-800">
                      {renderPhaseIcon(gen?.status ?? 'PENDING')}
                      <span>1. File Generation</span>
                    </div>
                    <span className="font-mono text-[11px] font-bold text-slate-700">
                      {gen && gen.percent >= 0 ? `${gen.percent.toFixed(1)}%` : '-'}
                    </span>
                  </div>
                  <div className="mt-1.5 flex items-center justify-between text-[11px] text-slate-500">
                    <span>
                      {gen?.completedFiles ?? 0}
                      {gen && gen.totalFiles >= 0 ? ` / ${gen.totalFiles}` : ''} files
                    </span>
                    <span className="font-mono">{formatDuration(gen?.durationMs)}</span>
                  </div>
                </div>

                <div
                  className={`rounded-lg border p-3 ${
                    concat?.status === 'RUNNING'
                      ? 'border-violet-300 bg-violet-50/50'
                      : concat?.status === 'COMPLETED'
                      ? 'border-emerald-200 bg-emerald-50/40'
                      : 'border-slate-200 bg-slate-50/60'
                  }`}
                >
                  <div className="flex items-center justify-between">
                    <div className="flex items-center gap-1.5 text-xs font-semibold text-slate-800">
                      {renderPhaseIcon(concat?.status ?? 'PENDING')}
                      <span>2. Concatenation</span>
                    </div>
                    <span className="font-mono text-[11px] font-bold text-slate-700">
                      {concat?.status === 'SKIPPED'
                        ? 'N/A'
                        : concat && concat.percent >= 0
                        ? `${concat.percent.toFixed(1)}%`
                        : '-'}
                    </span>
                  </div>
                  <div className="mt-1.5 flex items-center justify-between text-[11px] text-slate-500">
                    <span>
                      {concat?.status === 'SKIPPED'
                        ? 'Not applicable for mode'
                        : `${concat?.completedFiles ?? 0}${
                            concat && concat.totalFiles >= 0 ? ` / ${concat.totalFiles}` : ''
                          } merged`}
                    </span>
                    <span className="font-mono">{formatDuration(concat?.durationMs)}</span>
                  </div>
                </div>

                <div
                  className={`rounded-lg border p-3 ${
                    progress?.currentPhase === 'FINALIZING'
                      ? 'border-indigo-300 bg-indigo-50/50'
                      : effectiveStatus === 'COMPLETED'
                      ? 'border-emerald-200 bg-emerald-50/40'
                      : 'border-slate-200 bg-slate-50/60'
                  }`}
                >
                  <div className="flex items-center justify-between">
                    <div className="flex items-center gap-1.5 text-xs font-semibold text-slate-800">
                      {renderPhaseIcon(
                        effectiveStatus === 'COMPLETED'
                          ? 'COMPLETED'
                          : progress?.currentPhase === 'FINALIZING'
                          ? 'RUNNING'
                          : effectiveStatus === 'FAILED'
                          ? 'FAILED'
                          : 'PENDING'
                      )}
                      <span>3. Finalize &amp; DB Update</span>
                    </div>
                    <span className="font-mono text-[11px] font-bold text-slate-700">
                      {effectiveStatus === 'COMPLETED' ? '100%' : progress?.currentPhase === 'FINALIZING' ? 'Active' : '-'}
                    </span>
                  </div>
                  <div className="mt-1.5 truncate text-[11px] text-slate-500">
                    {effectiveStatus === 'COMPLETED'
                      ? 'All phases completed'
                      : progress?.currentPhase === 'FINALIZING'
                      ? progress.statusMessage
                      : 'Charges & status 10'}
                  </div>
                </div>
              </div>
            </div>
          </div>

          {/* Currently Processing Spotlight */}
          <div
            className={`rounded-xl border p-4 shadow-xs ${
              isRunning
                ? 'border-indigo-200 bg-gradient-to-r from-indigo-50 via-white to-violet-50'
                : effectiveStatus === 'COMPLETED'
                ? 'border-emerald-200 bg-emerald-50/50'
                : 'border-slate-200 bg-white'
            }`}
          >
            <div className="flex flex-wrap items-center justify-between gap-2">
              <div className="flex items-center gap-2">
                {isRunning ? (
                  <span className="relative flex h-2.5 w-2.5">
                    <span className="absolute inline-flex h-full w-full animate-ping rounded-full bg-indigo-400 opacity-75" />
                    <span className="relative inline-flex h-2.5 w-2.5 rounded-full bg-indigo-600" />
                  </span>
                ) : (
                  <CheckCircle2 className="h-4 w-4 text-emerald-600" />
                )}
                <span className="text-xs font-bold uppercase tracking-wider text-slate-700">
                  {isRunning
                    ? progress?.currentPhase === 'CONCATENATION'
                      ? 'Currently Concatenating File'
                      : progress?.currentPhase === 'GENERATION'
                      ? 'Currently Generating File'
                      : phaseDisplayName(progress?.currentPhase)
                    : `Execution ${effectiveStatus}`}
                </span>
              </div>
              <div className="flex items-center gap-1.5">
                {isRunning && progress?.currentCategory && (
                  <span className="rounded-md border border-violet-200 bg-violet-100/70 px-2 py-0.5 font-mono text-[10px] font-bold text-violet-800">
                    {progress.currentCategory}
                  </span>
                )}
                {progress?.currentDirectory && (
                  <span className="inline-flex items-center gap-1 rounded-md border border-slate-200 bg-white px-2 py-0.5 font-mono text-[10px] text-slate-600">
                    <FolderOpen className="h-3 w-3 text-slate-400 shrink-0" />
                    {progress.currentDirectory}
                  </span>
                )}
              </div>
            </div>

            <div className="mt-2.5">
              {isRunning && progress?.currentFile ? (
                <div className="space-y-1.5">
                  <div className="flex items-center gap-2 rounded-lg border border-indigo-100 bg-white px-3 py-2 font-mono text-xs font-semibold text-slate-900 break-all">
                    <FileCode2 className="h-4 w-4 text-indigo-600 shrink-0" />
                    <span>{progress.currentFile}</span>
                  </div>
                  {progress.currentTargetBatch && (
                    <div className="flex items-center gap-1.5 text-[11px] text-slate-600">
                      <Layers className="h-3.5 w-3.5 text-violet-500 shrink-0" />
                      <span>Target Batch File:</span>
                      <span className="font-mono font-semibold text-violet-700 break-all">
                        {progress.currentTargetBatch}
                      </span>
                    </div>
                  )}
                </div>
              ) : (
                <p className="text-xs text-slate-600">
                  {progress?.statusMessage || (isRunning ? 'Waiting for first file event...' : 'Execution finished.')}
                </p>
              )}
            </div>
          </div>

          {/* 4-Card KPI Strip */}
          <div className="grid gap-4 sm:grid-cols-2 lg:grid-cols-4">
            <div className="rounded-xl border border-slate-200 bg-white p-4 shadow-xs">
              <div className="flex items-center justify-between text-xs text-slate-500">
                <span>Generated Files</span>
                <FileCode2 className="h-4 w-4 text-indigo-500" />
              </div>
              <div className="mt-2 text-2xl font-bold tabular-nums text-slate-900">
                {gen?.completedFiles ?? 0}
                {gen && gen.totalFiles >= 0 && (
                  <span className="text-sm font-normal text-slate-400"> / {gen.totalFiles}</span>
                )}
              </div>
              <div className="mt-1 text-xs text-slate-500">
                {gen?.recordsProcessed ? `${gen.recordsProcessed.toLocaleString()} records` : 'XML / CSV output'}
              </div>
            </div>

            <div className="rounded-xl border border-slate-200 bg-white p-4 shadow-xs">
              <div className="flex items-center justify-between text-xs text-slate-500">
                <span>Concatenated Files</span>
                <Layers className="h-4 w-4 text-violet-500" />
              </div>
              <div className="mt-2 text-2xl font-bold tabular-nums text-slate-900">
                {concat?.completedFiles ?? 0}
                {concat && concat.totalFiles >= 0 && (
                  <span className="text-sm font-normal text-slate-400"> / {concat.totalFiles}</span>
                )}
              </div>
              <div className="mt-1 text-xs text-slate-500">
                {progress?.totalBatchesCreated ?? 0} output batch file(s)
              </div>
            </div>

            <div className="rounded-xl border border-slate-200 bg-white p-4 shadow-xs">
              <div className="flex items-center justify-between text-xs text-slate-500">
                <span>Throughput &amp; ETA</span>
                <Gauge className="h-4 w-4 text-emerald-500" />
              </div>
              <div className="mt-2 text-2xl font-bold tabular-nums text-slate-900">
                {progress && progress.filesPerSecond > 0 ? `${progress.filesPerSecond.toFixed(1)}/s` : '-'}
              </div>
              <div className="mt-1 flex items-center gap-1 text-xs text-slate-500">
                <Clock className="h-3.5 w-3.5 text-slate-400" />
                <span>
                  {isRunning
                    ? `ETA ${formatEta(progress?.estimatedRemainingSeconds)}`
                    : `Total ${formatDuration(progress?.elapsedMs)}`}
                </span>
              </div>
            </div>

            <div className="rounded-xl border border-slate-200 bg-white p-4 shadow-xs">
              <div className="flex items-center justify-between text-xs text-slate-500">
                <span>Output Volume</span>
                <HardDrive className="h-4 w-4 text-sky-500" />
              </div>
              <div className="mt-2 text-2xl font-bold tabular-nums text-slate-900">
                {formatBytes(progress?.totalBytesWritten ?? 0)}
              </div>
              <div className="mt-1 text-xs text-slate-500">
                {(gen?.failedFiles ?? 0) + (concat?.failedFiles ?? 0)} error(s)
              </div>
            </div>
          </div>

          {/* Concatenation Progress & Output Batch Files */}
          <div className="rounded-xl border border-slate-200 bg-white shadow-xs">
            <div className="flex flex-wrap items-center justify-between gap-2 border-b border-slate-100 px-5 py-3.5">
              <div className="flex items-center gap-2">
                <Layers className="h-4 w-4 text-violet-600" />
                <h3 className="text-sm font-semibold text-slate-900">
                  Concatenation Progress &amp; Output Batch Files
                </h3>
              </div>
              <span className="font-mono text-xs font-bold text-violet-700">
                {concat?.status === 'SKIPPED'
                  ? 'Not applicable for this job/mode'
                  : `${concat && concat.percent >= 0 ? concat.percent.toFixed(1) : '0.0'}% (${
                      concat?.completedFiles ?? 0
                    }${concat && concat.totalFiles >= 0 ? ` / ${concat.totalFiles}` : ''} files)`}
              </span>
            </div>

            {(progress?.categoryBreakdown?.length ?? 0) > 0 && (
              <div className="grid gap-3 border-b border-slate-100 bg-slate-50/60 p-4 sm:grid-cols-2">
                {progress!.categoryBreakdown.map((cat) => (
                  <div key={cat.category} className="rounded-lg border border-slate-200 bg-white p-3.5">
                    <div className="flex items-center justify-between text-xs">
                      <div className="flex items-center gap-2">
                        <span className="rounded bg-slate-900 px-2 py-0.5 font-mono text-[10px] font-bold text-white">
                          {cat.category}
                        </span>
                        <span className="font-medium text-slate-600">
                          {cat.completedFiles}
                          {cat.totalFiles > 0 ? ` / ${cat.totalFiles}` : ''} files
                        </span>
                      </div>
                      <span className="font-mono font-bold text-slate-900">{cat.percent.toFixed(1)}%</span>
                    </div>
                    <div className="mt-2 h-2 w-full overflow-hidden rounded-full bg-slate-100">
                      <div
                        className={`h-full rounded-full transition-all duration-300 ${
                          cat.status === 'COMPLETED' ? 'bg-emerald-500' : 'bg-violet-600'
                        }`}
                        style={{ width: `${Math.min(100, Math.max(0, cat.percent))}%` }}
                      />
                    </div>
                    <div className="mt-1.5 flex items-center justify-between text-[11px] text-slate-400">
                      <span>Status: {cat.status}</span>
                      <span>
                        {cat.batchesCompleted}
                        {cat.totalBatches > 0 ? ` / ${cat.totalBatches}` : ''} batch file(s)
                      </span>
                    </div>
                  </div>
                ))}
              </div>
            )}

            <div className="divide-y divide-slate-100">
              {(progress?.concatBatches?.length ?? 0) === 0 ? (
                <div className="px-5 py-7 text-center text-xs text-slate-400">
                  {concat?.status === 'SKIPPED'
                    ? 'This job/mode does not run batch concatenation. Launch a batch job (e.g. CASA Batch, Loan Batch, SOF Batch, VAT) to see concatenation progress.'
                    : concat?.status === 'PENDING'
                    ? 'Concatenation will begin automatically once file generation finishes.'
                    : 'No concatenation batch files created yet.'}
                </div>
              ) : (
                progress!.concatBatches.map((batch) => {
                  const isExpanded = Boolean(expandedBatches[batch.batchFileName]);
                  return (
                    <div key={batch.batchFileName} className="px-5 py-3.5 text-xs hover:bg-slate-50/70">
                      <div className="flex flex-wrap items-center justify-between gap-3">
                        <div className="flex items-center gap-2 min-w-0">
                          <button
                            onClick={() => toggleBatch(batch.batchFileName)}
                            className="rounded p-0.5 text-slate-400 hover:bg-slate-200 hover:text-slate-700"
                            title="Show merged source files"
                          >
                            {isExpanded ? (
                              <ChevronDown className="h-4 w-4" />
                            ) : (
                              <ChevronRight className="h-4 w-4" />
                            )}
                          </button>
                          <div className="min-w-0">
                            <div className="flex flex-wrap items-center gap-2">
                              <span className="font-mono font-semibold text-slate-900 break-all">
                                {batch.batchFileName}
                              </span>
                              {renderBatchStatusBadge(batch)}
                              {batch.category && (
                                <span className="rounded bg-slate-100 px-1.5 py-0.5 font-mono text-[10px] font-semibold text-slate-700">
                                  {batch.category}
                                </span>
                              )}
                            </div>
                            <div className="mt-0.5 text-[11px] text-slate-500">
                              {batch.directory ? `${batch.directory} · ` : ''}
                              {batch.processedInBatch}
                              {batch.expectedInBatch > 0 ? ` / ${batch.expectedInBatch}` : ''} source files ·{' '}
                              {formatBytes(batch.bytes)} · {formatDuration(batch.durationMs)}
                            </div>
                          </div>
                        </div>

                        <div className="flex items-center gap-3 shrink-0">
                          <div className="w-32">
                            <div className="h-2 w-full overflow-hidden rounded-full bg-slate-100">
                              <div
                                className={`h-full rounded-full transition-all duration-300 ${
                                  batch.status === 'COMPLETED'
                                    ? 'bg-emerald-500'
                                    : batch.status === 'EMPTY_SKIPPED'
                                    ? 'bg-slate-400'
                                    : 'bg-indigo-600'
                                }`}
                                style={{ width: `${Math.min(100, Math.max(0, batch.percent))}%` }}
                              />
                            </div>
                          </div>
                          <span className="w-11 text-right font-mono font-semibold text-slate-700">
                            {batch.percent.toFixed(0)}%
                          </span>
                        </div>
                      </div>

                      {isExpanded && (
                        <div className="mt-2.5 ml-6 rounded-lg border border-slate-200 bg-slate-50 p-3">
                          <div className="mb-1.5 text-[10px] font-semibold uppercase tracking-wider text-slate-500">
                            Merged Source Files ({batch.recentSourceFiles.length} recent shown)
                          </div>
                          {batch.recentSourceFiles.length === 0 ? (
                            <div className="text-[11px] text-slate-400">No source file details recorded.</div>
                          ) : (
                            <div className="flex flex-wrap gap-1.5">
                              {batch.recentSourceFiles.map((sf) => (
                                <span
                                  key={sf}
                                  className="rounded border border-slate-200 bg-white px-2 py-0.5 font-mono text-[10px] text-slate-700"
                                >
                                  {sf}
                                </span>
                              ))}
                            </div>
                          )}
                        </div>
                      )}
                    </div>
                  );
                })
              )}
            </div>
          </div>

          {/* Processed & Active Files Table */}
          <div className="rounded-xl border border-slate-200 bg-white shadow-xs">
            <div className="flex flex-wrap items-center justify-between gap-3 border-b border-slate-100 px-5 py-3.5">
              <div className="flex items-center gap-2">
                <Files className="h-4 w-4 text-indigo-600" />
                <h3 className="text-sm font-semibold text-slate-900">
                  Processed &amp; Active Files ({filteredFiles.length})
                </h3>
              </div>
              <div className="flex flex-wrap items-center gap-2">
                <div className="inline-flex rounded-lg border border-slate-200 bg-slate-50 p-0.5 text-xs">
                  {(['ALL', 'GENERATION', 'CONCATENATION'] as const).map((p) => (
                    <button
                      key={p}
                      onClick={() => setPhaseFilter(p)}
                      className={`rounded-md px-2.5 py-1 font-medium transition ${
                        phaseFilter === p
                          ? 'bg-white text-indigo-700 shadow-xs'
                          : 'text-slate-600 hover:text-slate-900'
                      }`}
                    >
                      {p === 'ALL' ? 'All Phases' : p === 'GENERATION' ? 'Generation' : 'Concatenation'}
                    </button>
                  ))}
                </div>
                <select
                  value={statusFilter}
                  onChange={(e) =>
                    setStatusFilter(e.target.value as 'ALL' | 'PROCESSING' | 'COMPLETED' | 'FAILED')
                  }
                  className="rounded-lg border border-slate-200 bg-white px-2.5 py-1.5 text-xs font-medium text-slate-700"
                >
                  <option value="ALL">All Statuses</option>
                  <option value="PROCESSING">In Progress</option>
                  <option value="COMPLETED">Completed</option>
                  <option value="FAILED">Failed</option>
                </select>
                <div className="relative">
                  <Search className="pointer-events-none absolute left-2.5 top-1/2 h-3.5 w-3.5 -translate-y-1/2 text-slate-400" />
                  <input
                    type="text"
                    value={fileSearch}
                    onChange={(e) => setFileSearch(e.target.value)}
                    placeholder="Filter file / account..."
                    className="w-52 rounded-lg border border-slate-200 bg-white pl-8 pr-3 py-1.5 text-xs text-slate-800 placeholder:text-slate-400"
                  />
                </div>
              </div>
            </div>

            <div className="max-h-96 overflow-y-auto">
              <table className="w-full text-left text-xs">
                <thead className="sticky top-0 border-b border-slate-100 bg-slate-50 text-[11px] uppercase tracking-wider text-slate-500">
                  <tr>
                    <th className="px-4 py-2.5">Phase</th>
                    <th className="px-4 py-2.5">File Name</th>
                    <th className="px-4 py-2.5">Status</th>
                    <th className="px-4 py-2.5">Details / Target Batch</th>
                    <th className="px-4 py-2.5 text-right">Size / Time</th>
                  </tr>
                </thead>
                <tbody className="divide-y divide-slate-100">
                  {filteredFiles.length === 0 ? (
                    <tr>
                      <td colSpan={5} className="px-4 py-8 text-center text-slate-400">
                        No matching file events yet.
                      </td>
                    </tr>
                  ) : (
                    filteredFiles.map((item) => (
                      <tr
                        key={`${item.sequence}-${item.fileName}`}
                        className={item.status === 'PROCESSING' ? 'bg-indigo-50/50' : 'hover:bg-slate-50/70'}
                      >
                        <td className="px-4 py-2.5">
                          <span
                            className={`rounded px-1.5 py-0.5 text-[10px] font-semibold ${
                              item.phase === 'CONCATENATION'
                                ? 'bg-violet-50 text-violet-700'
                                : 'bg-sky-50 text-sky-700'
                            }`}
                          >
                            {item.phase === 'CONCATENATION' ? 'CONCAT' : 'GEN'}
                          </span>
                        </td>
                        <td className="px-4 py-2.5 font-mono text-slate-900 max-w-md truncate" title={item.fileName}>
                          {item.fileName}
                        </td>
                        <td className="px-4 py-2.5">{renderFileStatusBadge(item)}</td>
                        <td className="px-4 py-2.5 text-slate-500 max-w-md truncate">
                          {item.phase === 'CONCATENATION' ? (
                            <span className="font-mono text-[11px]" title={item.targetBatch ?? ''}>
                              {item.category ? `[${item.category}] ` : ''}
                              {item.targetBatch ? `→ ${item.targetBatch}` : item.directory ?? '-'}
                            </span>
                          ) : (
                            <span>
                              {item.accountNumber ? `Acct ${item.accountNumber}` : ''}
                              {item.records !== null ? `${item.accountNumber ? ' · ' : ''}${item.records} txns` : ''}
                              {!item.accountNumber && item.records === null ? (item.directory ?? '-') : ''}
                            </span>
                          )}
                        </td>
                        <td className="px-4 py-2.5 text-right font-mono text-slate-600 whitespace-nowrap">
                          <div>{formatBytes(item.bytes)}</div>
                          <div className="text-[10px] text-slate-400">
                            {item.completedAt || item.startedAt}
                            {item.durationMs !== null ? ` (${formatDuration(item.durationMs)})` : ''}
                          </div>
                        </td>
                      </tr>
                    ))
                  )}
                </tbody>
              </table>
            </div>
          </div>
        </div>
      )}

      {/* Console Drawer when operator clicks Console */}
      <JobProgressDrawer
        job={consoleJob}
        initialTab="console"
        onClose={() => setConsoleJob(null)}
      />
    </div>
  );
}
