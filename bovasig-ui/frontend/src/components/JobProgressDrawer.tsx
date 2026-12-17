import { useEffect, useMemo, useRef, useState } from 'react';
import { useQueryClient } from '@tanstack/react-query';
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
  Search,
  Terminal,
  X,
  XCircle,
} from 'lucide-react';
import { api } from '../api/client';
import { StatusBadge } from './StatusBadge';
import type { ConcatBatch, FileProgressItem, JobProgress } from '../types/bovasig';

export interface InspectableJob {
  executionId: string;
  displayName: string;
  mainClass?: string;
  pid?: number | null;
  status: string;
  environment?: string;
  mode?: string | null;
}

interface JobProgressDrawerProps {
  job: InspectableJob | null;
  initialTab?: 'progress' | 'console';
  onClose: () => void;
}

export function formatBytes(bytes: number | null | undefined): string {
  if (bytes === null || bytes === undefined || bytes < 0) return '-';
  if (bytes < 1024) return `${bytes} B`;
  if (bytes < 1024 * 1024) return `${(bytes / 1024).toFixed(1)} KB`;
  if (bytes < 1024 * 1024 * 1024) return `${(bytes / (1024 * 1024)).toFixed(2)} MB`;
  return `${(bytes / (1024 * 1024 * 1024)).toFixed(2)} GB`;
}

export function formatDuration(ms: number | null | undefined): string {
  if (ms === null || ms === undefined || ms <= 0) return '0s';
  if (ms < 1000) return `${ms}ms`;
  const totalSec = Math.floor(ms / 1000);
  const mins = Math.floor(totalSec / 60);
  const secs = totalSec % 60;
  if (mins === 0) return `${secs}s`;
  const hrs = Math.floor(mins / 60);
  if (hrs === 0) return `${mins}m ${secs}s`;
  return `${hrs}h ${mins % 60}m`;
}

export function formatEta(seconds: number | null | undefined): string {
  if (seconds === null || seconds === undefined || seconds <= 0) return '-';
  if (seconds < 60) return `~${seconds}s`;
  const mins = Math.floor(seconds / 60);
  const secs = seconds % 60;
  if (mins < 60) return `~${mins}m ${secs}s`;
  return `~${Math.floor(mins / 60)}h ${mins % 60}m`;
}

export function phaseDisplayName(phase: string | null | undefined): string {
  switch ((phase || '').toUpperCase()) {
    case 'INIT':
      return 'Initializing';
    case 'GENERATION':
      return 'Generating Files';
    case 'CONCATENATION':
      return 'Concatenating';
    case 'FINALIZING':
      return 'Finalizing';
    case 'COMPLETED':
      return 'Completed';
    case 'FAILED':
      return 'Failed';
    case 'STOPPED':
      return 'Stopped';
    default:
      return phase || 'Running';
  }
}

export function JobProgressDrawer({ job, initialTab = 'progress', onClose }: JobProgressDrawerProps) {
  const qc = useQueryClient();
  const [activeTab, setActiveTab] = useState<'progress' | 'console'>(initialTab);
  const [liveStatus, setLiveStatus] = useState<string>(job?.status ?? 'RUNNING');
  const [progress, setProgress] = useState<JobProgress | null>(null);
  const [liveLogs, setLiveLogs] = useState<string[]>([]);
  const [autoScrollLogs, setAutoScrollLogs] = useState(true);
  const [logSearch, setLogSearch] = useState('');

  // File table filters
  const [phaseFilter, setPhaseFilter] = useState<'ALL' | 'GENERATION' | 'CONCATENATION'>('ALL');
  const [statusFilter, setStatusFilter] = useState<'ALL' | 'PROCESSING' | 'COMPLETED' | 'FAILED'>('ALL');
  const [fileSearch, setFileSearch] = useState('');
  const [expandedBatches, setExpandedBatches] = useState<Record<string, boolean>>({});

  const logBottomRef = useRef<HTMLDivElement>(null);

  useEffect(() => {
    setActiveTab(initialTab);
  }, [initialTab, job?.executionId]);

  useEffect(() => {
    if (!job) {
      setLiveLogs([]);
      setProgress(null);
      return;
    }
    setLiveStatus(job.status);
    setLiveLogs([]);
    setProgress(null);
    setExpandedBatches({});

    // Immediate REST snapshot so completed jobs render instantly
    api.getJavaJobProgress(job.executionId).then(setProgress).catch(() => {});

    const es = new EventSource(`/api/java/jobs/${encodeURIComponent(job.executionId)}/stream`, {
      withCredentials: true,
    });
    es.addEventListener('progress', (evt) => {
      try {
        const parsed = JSON.parse((evt as MessageEvent).data) as JobProgress;
        setProgress(parsed);
      } catch {
        // ignore malformed event
      }
    });
    es.addEventListener('log', (evt) => {
      setLiveLogs((prev) => {
        const next = [...prev, (evt as MessageEvent).data];
        return next.length > 2000 ? next.slice(next.length - 2000) : next;
      });
    });
    es.addEventListener('status', (evt) => {
      const nextStatus = (evt as MessageEvent).data;
      if (nextStatus) setLiveStatus(nextStatus);
      api.getJavaJobProgress(job.executionId).then(setProgress).catch(() => {});
      qc.invalidateQueries({ queryKey: ['java-jobs'] });
      qc.invalidateQueries({ queryKey: ['quartz-status'] });
      qc.invalidateQueries({ queryKey: ['dashboard-summary'] });
      es.close();
    });
    es.onerror = () => {
      es.close();
    };
    return () => es.close();
  }, [job?.executionId, qc]);

  useEffect(() => {
    if (activeTab === 'console' && autoScrollLogs) {
      logBottomRef.current?.scrollIntoView({ behavior: 'smooth' });
    }
  }, [liveLogs, activeTab, autoScrollLogs]);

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

  const filteredLogs = useMemo(() => {
    const q = logSearch.trim().toLowerCase();
    if (!q) return liveLogs;
    return liveLogs.filter((l) => l.toLowerCase().includes(q));
  }, [liveLogs, logSearch]);

  if (!job) return null;

  const isRunning = liveStatus === 'RUNNING';
  const overallPct = progress ? Math.min(100, Math.max(0, progress.overallPercent)) : isRunning ? 0 : 100;
  const gen = progress?.generation;
  const concat = progress?.concatenation;
  const showConcatSection =
    Boolean(progress?.expectsConcatenation) ||
    (concat && concat.status !== 'SKIPPED' && concat.status !== 'PENDING') ||
    (progress?.concatBatches?.length ?? 0) > 0;

  const toggleBatch = (name: string) => {
    setExpandedBatches((prev) => ({ ...prev, [name]: !prev[name] }));
  };

  const renderPhaseIcon = (status: string) => {
    if (status === 'COMPLETED') return <CheckCircle2 className="h-4 w-4 text-emerald-500" />;
    if (status === 'RUNNING') return <Loader2 className="h-4 w-4 animate-spin text-indigo-500" />;
    if (status === 'FAILED') return <XCircle className="h-4 w-4 text-rose-500" />;
    return <div className="h-3.5 w-3.5 rounded-full border-2 border-slate-300" />;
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

  return (
    <div className="fixed inset-0 z-40 flex justify-end bg-slate-950/55 backdrop-blur-[1px]">
      <div className="flex h-full w-full max-w-4xl flex-col bg-slate-50 text-slate-900 shadow-2xl">
        {/* Top Dark Header */}
        <div className="border-b border-slate-800 bg-slate-950 px-5 py-4 text-slate-100">
          <div className="flex items-start justify-between gap-4">
            <div className="min-w-0">
              <div className="flex flex-wrap items-center gap-2.5">
                <Activity className="h-4 w-4 text-indigo-400 shrink-0" />
                <h3 className="truncate text-sm font-bold text-white">{job.displayName}</h3>
                <StatusBadge status={liveStatus} />
                {progress?.activeSubJob && (
                  <span className="rounded bg-indigo-500/20 px-2 py-0.5 text-[11px] font-medium text-indigo-300 ring-1 ring-indigo-400/30">
                    Sub-job: {progress.activeSubJob}
                  </span>
                )}
              </div>
              <p className="mt-1 font-mono text-[11px] text-slate-400">
                Exec {job.executionId}
                {job.pid ? ` · PID ${job.pid}` : ''}
                {job.mainClass ? ` · ${job.mainClass}` : ''}
                {job.environment ? ` · ${job.environment}` : ''}
                {job.mode ? ` (${job.mode})` : ''}
                {progress ? ` · Elapsed ${formatDuration(progress.elapsedMs)}` : ''}
              </p>
            </div>
            <div className="flex items-center gap-2 shrink-0">
              <a
                href={api.getJavaJobManifestUrl(job.executionId)}
                download
                className="inline-flex items-center gap-1.5 rounded-lg border border-slate-700 bg-slate-900 px-2.5 py-1.5 text-[11px] font-medium text-slate-200 hover:bg-slate-800"
                title="Download CSV manifest of all generated & concatenated files"
              >
                <Download className="h-3.5 w-3.5 text-indigo-400" />
                Export CSV
              </a>
              <button
                onClick={onClose}
                className="rounded-lg p-1.5 text-slate-400 hover:bg-slate-800 hover:text-white"
              >
                <X className="h-4 w-4" />
              </button>
            </div>
          </div>

          {/* Tab Switcher */}
          <div className="mt-4 flex items-center gap-2">
            <button
              onClick={() => setActiveTab('progress')}
              className={`inline-flex items-center gap-1.5 rounded-lg px-3 py-1.5 text-xs font-semibold transition ${
                activeTab === 'progress'
                  ? 'bg-indigo-600 text-white shadow-xs'
                  : 'bg-slate-900 text-slate-300 hover:bg-slate-800 hover:text-white'
              }`}
            >
              <Files className="h-3.5 w-3.5" />
              File Progress &amp; Concatenation
              {progress && (
                <span className="ml-1 rounded bg-white/15 px-1.5 py-0.5 font-mono text-[10px]">
                  {overallPct.toFixed(1)}%
                </span>
              )}
            </button>
            <button
              onClick={() => setActiveTab('console')}
              className={`inline-flex items-center gap-1.5 rounded-lg px-3 py-1.5 text-xs font-semibold transition ${
                activeTab === 'console'
                  ? 'bg-indigo-600 text-white shadow-xs'
                  : 'bg-slate-900 text-slate-300 hover:bg-slate-800 hover:text-white'
              }`}
            >
              <Terminal className="h-3.5 w-3.5" />
              Live Console
              <span className="ml-1 rounded bg-white/15 px-1.5 py-0.5 font-mono text-[10px]">
                {liveLogs.length}
              </span>
            </button>
          </div>
        </div>

        {/* Body */}
        {activeTab === 'progress' ? (
          <div className="flex-1 overflow-y-auto p-5 space-y-5">
            {/* Pipeline Stepper */}
            <div className="rounded-xl border border-slate-200 bg-white p-4 shadow-xs">
              <div className="flex items-center justify-between mb-3">
                <span className="text-xs font-semibold text-slate-700">Pipeline Stage Progress</span>
                <span className="font-mono text-xs font-bold text-indigo-700">
                  Overall {overallPct.toFixed(1)}%
                </span>
              </div>
              <div className="h-2.5 w-full overflow-hidden rounded-full bg-slate-100">
                <div
                  className={`h-full rounded-full transition-all duration-300 ${
                    liveStatus === 'FAILED'
                      ? 'bg-rose-500'
                      : liveStatus === 'STOPPED'
                      ? 'bg-amber-500'
                      : liveStatus === 'COMPLETED'
                      ? 'bg-emerald-500'
                      : 'bg-indigo-600'
                  }`}
                  style={{ width: `${overallPct}%` }}
                />
              </div>

              <div className="mt-4 grid gap-3 sm:grid-cols-3">
                {/* Step 1: File Generation */}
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

                {/* Step 2: Concatenation */}
                <div
                  className={`rounded-lg border p-3 ${
                    concat?.status === 'RUNNING'
                      ? 'border-indigo-300 bg-indigo-50/50'
                      : concat?.status === 'COMPLETED'
                      ? 'border-emerald-200 bg-emerald-50/40'
                      : 'border-slate-200 bg-slate-50/60'
                  }`}
                >
                  <div className="flex items-center justify-between">
                    <div className="flex items-center gap-1.5 text-xs font-semibold text-slate-800">
                      {renderPhaseIcon(concat?.status ?? (showConcatSection ? 'PENDING' : 'SKIPPED'))}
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

                {/* Step 3: Finalize */}
                <div
                  className={`rounded-lg border p-3 ${
                    progress?.currentPhase === 'FINALIZING'
                      ? 'border-indigo-300 bg-indigo-50/50'
                      : liveStatus === 'COMPLETED'
                      ? 'border-emerald-200 bg-emerald-50/40'
                      : 'border-slate-200 bg-slate-50/60'
                  }`}
                >
                  <div className="flex items-center justify-between">
                    <div className="flex items-center gap-1.5 text-xs font-semibold text-slate-800">
                      {renderPhaseIcon(
                        liveStatus === 'COMPLETED'
                          ? 'COMPLETED'
                          : progress?.currentPhase === 'FINALIZING'
                          ? 'RUNNING'
                          : liveStatus === 'FAILED'
                          ? 'FAILED'
                          : 'PENDING'
                      )}
                      <span>3. Finalize &amp; DB Update</span>
                    </div>
                    <span className="font-mono text-[11px] font-bold text-slate-700">
                      {liveStatus === 'COMPLETED' ? '100%' : progress?.currentPhase === 'FINALIZING' ? 'Active' : '-'}
                    </span>
                  </div>
                  <div className="mt-1.5 truncate text-[11px] text-slate-500">
                    {liveStatus === 'COMPLETED'
                      ? 'All phases completed'
                      : progress?.currentPhase === 'FINALIZING'
                      ? progress.statusMessage
                      : 'Charges & status 10'}
                  </div>
                </div>
              </div>
            </div>

            {/* Currently Processing Spotlight */}
            <div
              className={`rounded-xl border p-4 shadow-xs ${
                isRunning
                  ? 'border-indigo-200 bg-gradient-to-r from-indigo-50 via-white to-sky-50'
                  : liveStatus === 'COMPLETED'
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
                      : `Execution ${liveStatus}`}
                  </span>
                </div>
                <div className="flex items-center gap-1.5">
                  {progress?.currentCategory && (
                    <span className="rounded-md border border-indigo-200 bg-indigo-100/70 px-2 py-0.5 font-mono text-[10px] font-bold text-indigo-800">
                      {progress.currentCategory}
                    </span>
                  )}
                  {progress?.currentDirectory && (
                    <span className="inline-flex items-center gap-1 rounded-md border border-slate-200 bg-white px-2 py-0.5 font-mono text-[10px] text-slate-600 max-w-xs truncate">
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

            {/* 4-Card Live Metrics Strip */}
            <div className="grid gap-3 sm:grid-cols-2 lg:grid-cols-4">
              <div className="rounded-xl border border-slate-200 bg-white p-3.5 shadow-xs">
                <div className="flex items-center justify-between text-[11px] text-slate-500">
                  <span>Generated Files</span>
                  <FileCode2 className="h-3.5 w-3.5 text-indigo-500" />
                </div>
                <div className="mt-1.5 text-lg font-bold tabular-nums text-slate-900">
                  {gen?.completedFiles ?? 0}
                  {gen && gen.totalFiles >= 0 && (
                    <span className="text-xs font-normal text-slate-400"> / {gen.totalFiles}</span>
                  )}
                </div>
                <div className="mt-0.5 text-[11px] text-slate-500">
                  {gen?.recordsProcessed ? `${gen.recordsProcessed.toLocaleString()} records` : 'XML / CSV output'}
                </div>
              </div>

              <div className="rounded-xl border border-slate-200 bg-white p-3.5 shadow-xs">
                <div className="flex items-center justify-between text-[11px] text-slate-500">
                  <span>Concatenated</span>
                  <Layers className="h-3.5 w-3.5 text-violet-500" />
                </div>
                <div className="mt-1.5 text-lg font-bold tabular-nums text-slate-900">
                  {concat?.completedFiles ?? 0}
                  {concat && concat.totalFiles >= 0 && (
                    <span className="text-xs font-normal text-slate-400"> / {concat.totalFiles}</span>
                  )}
                </div>
                <div className="mt-0.5 text-[11px] text-slate-500">
                  {progress?.totalBatchesCreated ?? 0} batch file(s) created
                </div>
              </div>

              <div className="rounded-xl border border-slate-200 bg-white p-3.5 shadow-xs">
                <div className="flex items-center justify-between text-[11px] text-slate-500">
                  <span>Throughput &amp; ETA</span>
                  <Gauge className="h-3.5 w-3.5 text-emerald-500" />
                </div>
                <div className="mt-1.5 text-lg font-bold tabular-nums text-slate-900">
                  {progress && progress.filesPerSecond > 0 ? `${progress.filesPerSecond.toFixed(1)}/s` : '-'}
                </div>
                <div className="mt-0.5 flex items-center gap-1 text-[11px] text-slate-500">
                  <Clock className="h-3 w-3 text-slate-400" />
                  <span>
                    {isRunning
                      ? `ETA ${formatEta(progress?.estimatedRemainingSeconds)}`
                      : `Total ${formatDuration(progress?.elapsedMs)}`}
                  </span>
                </div>
              </div>

              <div className="rounded-xl border border-slate-200 bg-white p-3.5 shadow-xs">
                <div className="flex items-center justify-between text-[11px] text-slate-500">
                  <span>Output Volume</span>
                  <HardDrive className="h-3.5 w-3.5 text-sky-500" />
                </div>
                <div className="mt-1.5 text-lg font-bold tabular-nums text-slate-900">
                  {formatBytes(progress?.totalBytesWritten ?? 0)}
                </div>
                <div className="mt-0.5 text-[11px] text-slate-500">
                  {(gen?.failedFiles ?? 0) + (concat?.failedFiles ?? 0) > 0 ? (
                    <span className="text-rose-600 font-semibold">
                      {(gen?.failedFiles ?? 0) + (concat?.failedFiles ?? 0)} file error(s)
                    </span>
                  ) : (
                    '0 errors'
                  )}
                </div>
              </div>
            </div>

            {/* Concatenation Breakdown & Batch Files */}
            {showConcatSection && (
              <div className="rounded-xl border border-slate-200 bg-white shadow-xs">
                <div className="flex flex-wrap items-center justify-between gap-2 border-b border-slate-100 px-4 py-3">
                  <div className="flex items-center gap-2">
                    <Layers className="h-4 w-4 text-violet-600" />
                    <h4 className="text-xs font-bold text-slate-900">
                      Concatenation Progress &amp; Output Batch Files
                    </h4>
                  </div>
                  <span className="font-mono text-xs font-semibold text-violet-700">
                    {concat && concat.percent >= 0 ? `${concat.percent.toFixed(1)}%` : '0.0%'} (
                    {concat?.completedFiles ?? 0}
                    {concat && concat.totalFiles >= 0 ? ` / ${concat.totalFiles}` : ''} files)
                  </span>
                </div>

                {/* Category Breakdown (FOREIGN / LOCAL) */}
                {(progress?.categoryBreakdown?.length ?? 0) > 0 && (
                  <div className="grid gap-3 border-b border-slate-100 bg-slate-50/60 p-4 sm:grid-cols-2">
                    {progress!.categoryBreakdown.map((cat) => (
                      <div key={cat.category} className="rounded-lg border border-slate-200 bg-white p-3">
                        <div className="flex items-center justify-between text-xs">
                          <div className="flex items-center gap-2">
                            <span className="rounded bg-slate-900 px-1.5 py-0.5 font-mono text-[10px] font-bold text-white">
                              {cat.category}
                            </span>
                            <span className="text-[11px] font-medium text-slate-600">
                              {cat.completedFiles}
                              {cat.totalFiles > 0 ? ` / ${cat.totalFiles}` : ''} files
                            </span>
                          </div>
                          <span className="font-mono text-xs font-bold text-slate-800">
                            {cat.percent.toFixed(1)}%
                          </span>
                        </div>
                        <div className="mt-2 h-1.5 w-full overflow-hidden rounded-full bg-slate-100">
                          <div
                            className={`h-full rounded-full transition-all duration-300 ${
                              cat.status === 'COMPLETED' ? 'bg-emerald-500' : 'bg-violet-600'
                            }`}
                            style={{ width: `${Math.min(100, Math.max(0, cat.percent))}%` }}
                          />
                        </div>
                        <div className="mt-1.5 flex items-center justify-between text-[10px] text-slate-400">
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

                {/* Batch Files Table */}
                <div className="divide-y divide-slate-100">
                  {(progress?.concatBatches?.length ?? 0) === 0 ? (
                    <div className="px-4 py-6 text-center text-xs text-slate-400">
                      {concat?.status === 'PENDING'
                        ? 'Concatenation will begin automatically after file generation finishes.'
                        : 'No concatenation batch files created yet.'}
                    </div>
                  ) : (
                    progress!.concatBatches.map((batch) => {
                      const isExpanded = Boolean(expandedBatches[batch.batchFileName]);
                      return (
                        <div key={batch.batchFileName} className="px-4 py-3 text-xs hover:bg-slate-50/70">
                          <div className="flex flex-wrap items-center justify-between gap-2">
                            <div className="flex items-center gap-2 min-w-0">
                              <button
                                onClick={() => toggleBatch(batch.batchFileName)}
                                className="rounded p-0.5 text-slate-400 hover:bg-slate-200 hover:text-slate-700"
                                title="Show merged source files"
                              >
                                {isExpanded ? (
                                  <ChevronDown className="h-3.5 w-3.5" />
                                ) : (
                                  <ChevronRight className="h-3.5 w-3.5" />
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
                              <div className="w-24">
                                <div className="h-1.5 w-full overflow-hidden rounded-full bg-slate-100">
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
                              <span className="w-11 text-right font-mono text-[11px] font-semibold text-slate-700">
                                {batch.percent.toFixed(0)}%
                              </span>
                            </div>
                          </div>

                          {isExpanded && (
                            <div className="mt-2.5 ml-6 rounded-lg border border-slate-200 bg-slate-50 p-2.5">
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
            )}

            {/* Live File Processing Feed */}
            <div className="rounded-xl border border-slate-200 bg-white shadow-xs">
              <div className="flex flex-wrap items-center justify-between gap-3 border-b border-slate-100 px-4 py-3">
                <div className="flex items-center gap-2">
                  <Files className="h-4 w-4 text-indigo-600" />
                  <h4 className="text-xs font-bold text-slate-900">
                    Processed &amp; Active Files ({filteredFiles.length})
                  </h4>
                </div>
                <div className="flex flex-wrap items-center gap-2">
                  {/* Phase filter */}
                  <div className="inline-flex rounded-lg border border-slate-200 bg-slate-50 p-0.5 text-[11px]">
                    {(['ALL', 'GENERATION', 'CONCATENATION'] as const).map((p) => (
                      <button
                        key={p}
                        onClick={() => setPhaseFilter(p)}
                        className={`rounded-md px-2 py-1 font-medium transition ${
                          phaseFilter === p
                            ? 'bg-white text-indigo-700 shadow-xs'
                            : 'text-slate-600 hover:text-slate-900'
                        }`}
                      >
                        {p === 'ALL' ? 'All Phases' : p === 'GENERATION' ? 'Generation' : 'Concatenation'}
                      </button>
                    ))}
                  </div>
                  {/* Status filter */}
                  <select
                    value={statusFilter}
                    onChange={(e) =>
                      setStatusFilter(e.target.value as 'ALL' | 'PROCESSING' | 'COMPLETED' | 'FAILED')
                    }
                    className="rounded-lg border border-slate-200 bg-white px-2 py-1 text-[11px] font-medium text-slate-700"
                  >
                    <option value="ALL">All Statuses</option>
                    <option value="PROCESSING">In Progress</option>
                    <option value="COMPLETED">Completed</option>
                    <option value="FAILED">Failed</option>
                  </select>
                  {/* Search */}
                  <div className="relative">
                    <Search className="pointer-events-none absolute left-2 top-1/2 h-3 w-3 -translate-y-1/2 text-slate-400" />
                    <input
                      type="text"
                      value={fileSearch}
                      onChange={(e) => setFileSearch(e.target.value)}
                      placeholder="Filter file / account..."
                      className="w-44 rounded-lg border border-slate-200 bg-white pl-7 pr-2.5 py-1 text-[11px] text-slate-800 placeholder:text-slate-400"
                    />
                  </div>
                </div>
              </div>

              <div className="max-h-80 overflow-y-auto">
                <table className="w-full text-left text-[11px]">
                  <thead className="sticky top-0 border-b border-slate-100 bg-slate-50 text-[10px] uppercase tracking-wider text-slate-500">
                    <tr>
                      <th className="px-3.5 py-2">Phase</th>
                      <th className="px-3.5 py-2">File Name</th>
                      <th className="px-3.5 py-2">Status</th>
                      <th className="px-3.5 py-2">Details / Target Batch</th>
                      <th className="px-3.5 py-2 text-right">Size / Time</th>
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
                          <td className="px-3.5 py-2">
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
                          <td className="px-3.5 py-2 font-mono text-slate-900 max-w-xs truncate" title={item.fileName}>
                            {item.fileName}
                          </td>
                          <td className="px-3.5 py-2">{renderFileStatusBadge(item)}</td>
                          <td className="px-3.5 py-2 text-slate-500 max-w-xs truncate">
                            {item.phase === 'CONCATENATION' ? (
                              <span className="font-mono text-[10px]" title={item.targetBatch ?? ''}>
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
                          <td className="px-3.5 py-2 text-right font-mono text-slate-600 whitespace-nowrap">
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
        ) : (
          /* Live Console Tab */
          <div className="flex flex-1 flex-col bg-slate-950 text-slate-100 min-h-0">
            <div className="flex flex-wrap items-center justify-between gap-2 border-b border-slate-800 px-4 py-2.5 text-xs">
              <div className="relative">
                <Search className="pointer-events-none absolute left-2.5 top-1/2 h-3.5 w-3.5 -translate-y-1/2 text-slate-500" />
                <input
                  type="text"
                  value={logSearch}
                  onChange={(e) => setLogSearch(e.target.value)}
                  placeholder="Filter console lines..."
                  className="w-64 rounded-lg border border-slate-800 bg-slate-900 pl-8 pr-3 py-1 text-xs text-slate-200 placeholder:text-slate-500"
                />
              </div>
              <label className="flex items-center gap-1.5 text-[11px] text-slate-400">
                <input
                  type="checkbox"
                  checked={autoScrollLogs}
                  onChange={(e) => setAutoScrollLogs(e.target.checked)}
                  className="rounded border-slate-700 bg-slate-900"
                />
                Auto-scroll
              </label>
            </div>
            <div className="flex-1 overflow-y-auto p-4 font-mono text-xs leading-relaxed text-emerald-300">
              {filteredLogs.length === 0 ? (
                <div className="text-slate-500">Waiting for output stream...</div>
              ) : (
                filteredLogs.map((line, idx) => (
                  <div
                    key={idx}
                    className={`whitespace-pre-wrap break-all ${
                      line.includes('ERROR') || line.includes('Error:')
                        ? 'text-rose-400'
                        : line.includes('[PROGRESS]')
                        ? 'text-sky-300'
                        : 'text-emerald-300'
                    }`}
                  >
                    {line}
                  </div>
                ))
              )}
              <div ref={logBottomRef} />
            </div>
          </div>
        )}
      </div>
    </div>
  );
}
