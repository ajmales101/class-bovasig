import { useEffect, useState } from 'react';
import { useMutation, useQuery, useQueryClient } from '@tanstack/react-query';
import { Activity, FileCode2, Layers, Play, Radio, RotateCw, Square, Terminal, X, Zap } from 'lucide-react';
import { api } from '../api/client';
import { ConfirmModal } from '../components/ConfirmModal';
import {
  JobProgressDrawer,
  phaseDisplayName,
  type InspectableJob,
} from '../components/JobProgressDrawer';
import { StatusBadge } from '../components/StatusBadge';
import type { JavaJobCatalogItem, JavaJobExecution } from '../types/bovasig';

interface JavaJobsPageProps {
  canOperate: boolean;
  defaultEnv: string;
  refetchInterval: number | false;
  initialInspectExecId?: string | null;
  onClearInitialInspect?: () => void;
}

export function JavaJobsPage({
  canOperate,
  defaultEnv,
  refetchInterval,
  initialInspectExecId,
  onClearInitialInspect,
}: JavaJobsPageProps) {
  const qc = useQueryClient();
  const [banner, setBanner] = useState<{ ok: boolean; msg: string } | null>(null);
  const [showStartModal, setShowStartModal] = useState(false);

  // Start form state
  const [selectedKey, setSelectedKey] = useState('xml-bov');
  const [env, setEnv] = useState(defaultEnv || 'GSIT');
  const [mode, setMode] = useState('batch');
  const [processId, setProcessId] = useState('');
  const [highMemory, setHighMemory] = useState(false);
  const [createManualDb, setCreateManualDb] = useState(false);

  // Live Progress & Console Drawer
  const [inspectJob, setInspectJob] = useState<InspectableJob | null>(null);
  const [inspectTab, setInspectTab] = useState<'progress' | 'console'>('progress');

  const [confirmState, setConfirmState] = useState<{
    title: string;
    description: string;
    confirmLabel: string;
    danger?: boolean;
    action: () => Promise<void>;
  } | null>(null);

  const catalogQuery = useQuery({
    queryKey: ['java-catalog'],
    queryFn: api.getJavaCatalog,
  });

  const jobsQuery = useQuery({
    queryKey: ['java-jobs'],
    queryFn: api.listJavaJobs,
    refetchInterval,
  });

  const hostQuery = useQuery({
    queryKey: ['java-host-processes'],
    queryFn: api.listHostJavaProcesses,
    refetchInterval,
  });

  const selectedCatalogItem: JavaJobCatalogItem | undefined = (catalogQuery.data ?? []).find(
    (c) => c.key === selectedKey
  );

  const openDrawer = (j: JavaJobExecution, tab: 'progress' | 'console') => {
    setInspectTab(tab);
    setInspectJob({
      executionId: j.executionId,
      displayName: j.displayName,
      mainClass: j.mainClass,
      pid: j.pid,
      status: j.status,
      environment: j.environment,
      mode: j.mode,
    });
  };

  useEffect(() => {
    if (!initialInspectExecId || !jobsQuery.data) return;
    const match = jobsQuery.data.find((j) => j.executionId === initialInspectExecId);
    if (match) {
      openDrawer(match, 'progress');
      onClearInitialInspect?.();
    }
  }, [initialInspectExecId, jobsQuery.data, onClearInitialInspect]);

  const startMut = useMutation({
    mutationFn: () =>
      api.startJavaJob({
        jobKey: selectedKey,
        environment: env,
        mode: selectedCatalogItem?.supportsMode ? mode : null,
        processId: processId.trim() ? Number(processId.trim()) : null,
        highMemory,
        createManualDbProcess: createManualDb,
      }),
    onSuccess: (res) => {
      setBanner({ ok: res.success, msg: res.message });
      if (res.success) {
        setShowStartModal(false);
        qc.invalidateQueries({ queryKey: ['java-jobs'] });
        qc.invalidateQueries({ queryKey: ['dashboard-summary'] });
        if (res.data) {
          openDrawer(res.data, 'progress');
        }
      }
    },
    onError: (err) => setBanner({ ok: false, msg: err instanceof Error ? err.message : 'Start failed' }),
  });

  const handleSelectJob = (key: string) => {
    setSelectedKey(key);
    const item = (catalogQuery.data ?? []).find((c) => c.key === key);
    if (item) {
      setMode(item.availableModes[0] ?? '');
      setHighMemory(item.highMemoryDefault);
    }
  };

  const runStop = async (fn: () => Promise<{ success: boolean; message: string; data?: unknown }>) => {
    try {
      const res = await fn();
      setBanner({ ok: res.success, msg: res.message });
      qc.invalidateQueries({ queryKey: ['java-jobs'] });
      qc.invalidateQueries({ queryKey: ['java-host-processes'] });
      qc.invalidateQueries({ queryKey: ['dashboard-summary'] });
      const maybeExec = res.data as JavaJobExecution | undefined;
      if (res.success && maybeExec?.executionId && maybeExec.status === 'RUNNING') {
        openDrawer(maybeExec, 'progress');
      }
    } catch (err) {
      setBanner({ ok: false, msg: err instanceof Error ? err.message : 'Operation failed' });
    } finally {
      setConfirmState(null);
    }
  };

  return (
    <div className="space-y-6">
      <div className="flex flex-wrap items-center justify-between gap-4">
        <div>
          <h1 className="text-xl font-bold text-slate-900">Java Jobs &amp; Live Console</h1>
          <p className="text-sm text-slate-500">
            Launch <span className="font-mono">class-bovasig.jar</span> jobs on demand, stream stdout/stderr in real time, and monitor/stop host JVMs.
          </p>
        </div>
        {canOperate && (
          <button
            onClick={() => setShowStartModal(true)}
            className="inline-flex items-center gap-1.5 rounded-lg bg-indigo-600 px-4 py-2 text-xs font-semibold text-white shadow-xs hover:bg-indigo-500"
          >
            <Play className="h-3.5 w-3.5" />
            Start Java Job
          </button>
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

      {/* Managed Executions */}
      <div className="rounded-xl border border-slate-200 bg-white shadow-xs">
        <div className="flex items-center justify-between border-b border-slate-100 px-5 py-3.5">
          <div className="flex items-center gap-2">
            <Terminal className="h-4 w-4 text-indigo-600" />
            <h2 className="text-sm font-semibold text-slate-900">UI-Managed Java Executions</h2>
          </div>
          <span className="text-xs text-slate-400">{(jobsQuery.data ?? []).length} tracked runs</span>
        </div>
        <div className="overflow-x-auto">
          <table className="w-full text-left text-xs">
            <thead className="border-b border-slate-100 bg-slate-50 text-[11px] uppercase tracking-wider text-slate-500">
              <tr>
                <th className="px-4 py-3">Exec / PID</th>
                <th className="px-4 py-3">Job &amp; Main Class</th>
                <th className="px-4 py-3">Env / Mode / PR_ID</th>
                <th className="px-4 py-3">File Generation &amp; Concatenation</th>
                <th className="px-4 py-3">Status</th>
                <th className="px-4 py-3">Started / Ended</th>
                <th className="px-4 py-3 text-right">Actions</th>
              </tr>
            </thead>
            <tbody className="divide-y divide-slate-100">
              {(jobsQuery.data ?? []).length === 0 ? (
                <tr>
                  <td colSpan={7} className="px-4 py-10 text-center text-slate-400">
                    No Java jobs launched from the UI yet. Click <strong>Start Java Job</strong> to run one.
                  </td>
                </tr>
              ) : (
                (jobsQuery.data ?? []).map((j) => {
                  const prog = j.progress;
                  const pct = prog ? Math.min(100, Math.max(0, prog.overallPercent)) : j.status === 'COMPLETED' ? 100 : 0;
                  const activePhase = prog?.currentPhase ?? (j.status === 'COMPLETED' ? 'COMPLETED' : 'INIT');
                  const genCount = prog?.generation;
                  const concatCount = prog?.concatenation;
                  return (
                  <tr key={j.executionId} className="hover:bg-slate-50/70">
                    <td className="px-4 py-3 font-mono">
                      <div className="font-semibold text-slate-900">{j.executionId}</div>
                      <div className="text-[11px] text-slate-500">PID {j.pid ?? '-'}</div>
                    </td>
                    <td className="px-4 py-3">
                      <div className="font-medium text-slate-900">{j.displayName}</div>
                      <div className="font-mono text-[11px] text-slate-400">{j.mainClass}</div>
                    </td>
                    <td className="px-4 py-3 font-mono text-[11px] text-slate-700">
                      <div>
                        {j.environment}
                        {j.mode ? ` · ${j.mode}` : ''}
                        {j.highMemory ? ' · 5GB' : ''}
                      </div>
                      <div className="text-slate-400">PR_ID: {j.processId ?? '-'} · by {j.triggeredBy}</div>
                    </td>
                    <td className="px-4 py-3 min-w-[260px] max-w-sm">
                      <button
                        type="button"
                        onClick={() => openDrawer(j, 'progress')}
                        className="w-full text-left group"
                        title="Click to open live file generation & concatenation progress"
                      >
                        <div className="flex items-center justify-between gap-2 text-[11px]">
                          <span className="inline-flex items-center gap-1 font-semibold text-slate-700 group-hover:text-indigo-700">
                            {activePhase === 'CONCATENATION' ? (
                              <Layers className="h-3 w-3 text-violet-600" />
                            ) : (
                              <FileCode2 className="h-3 w-3 text-indigo-600" />
                            )}
                            {phaseDisplayName(activePhase)}
                            {prog?.currentCategory ? ` (${prog.currentCategory})` : ''}
                          </span>
                          <span className="font-mono font-bold text-indigo-700">{pct.toFixed(1)}%</span>
                        </div>
                        <div className="mt-1 h-1.5 w-full overflow-hidden rounded-full bg-slate-100">
                          <div
                            className={`h-full rounded-full transition-all duration-300 ${
                              j.status === 'FAILED'
                                ? 'bg-rose-500'
                                : j.status === 'STOPPED'
                                ? 'bg-amber-500'
                                : j.status === 'COMPLETED'
                                ? 'bg-emerald-500'
                                : activePhase === 'CONCATENATION'
                                ? 'bg-violet-600'
                                : 'bg-indigo-600'
                            }`}
                            style={{ width: `${pct}%` }}
                          />
                        </div>
                        <div className="mt-1 flex items-center justify-between gap-2 text-[10px] text-slate-500">
                          <span className="font-mono truncate" title={prog?.currentFile ?? prog?.statusMessage ?? ''}>
                            {j.status === 'RUNNING' && prog?.currentFile
                              ? prog.currentFile
                              : prog?.statusMessage || 'Click to inspect'}
                          </span>
                          <span className="shrink-0 font-mono text-slate-400">
                            {genCount && (genCount.completedFiles > 0 || genCount.totalFiles > 0)
                              ? `G:${genCount.completedFiles}${genCount.totalFiles > 0 ? `/${genCount.totalFiles}` : ''}`
                              : ''}
                            {concatCount && concatCount.status !== 'SKIPPED' && (concatCount.completedFiles > 0 || concatCount.totalFiles > 0)
                              ? ` · C:${concatCount.completedFiles}${concatCount.totalFiles > 0 ? `/${concatCount.totalFiles}` : ''}`
                              : ''}
                          </span>
                        </div>
                      </button>
                    </td>
                    <td className="px-4 py-3">
                      <StatusBadge status={j.status} />
                      {j.exitCode !== null && (
                        <div className="mt-0.5 font-mono text-[10px] text-slate-400">exit {j.exitCode}</div>
                      )}
                    </td>
                    <td className="px-4 py-3 font-mono text-[11px] text-slate-600">
                      <div>S: {j.startedAt}</div>
                      <div>E: {j.endedAt || '-'}</div>
                    </td>
                    <td className="px-4 py-3 text-right">
                      <div className="inline-flex items-center gap-1.5">
                        <button
                          onClick={() => openDrawer(j, 'progress')}
                          className="inline-flex items-center gap-1 rounded-md border border-indigo-200 bg-indigo-50 px-2.5 py-1 text-[11px] font-medium text-indigo-700 hover:bg-indigo-100"
                        >
                          <Activity className="h-3 w-3" />
                          Files ({pct.toFixed(0)}%)
                        </button>
                        <button
                          onClick={() => openDrawer(j, 'console')}
                          className="inline-flex items-center gap-1 rounded-md border border-slate-200 bg-white px-2.5 py-1 text-[11px] font-medium text-slate-700 hover:bg-slate-50"
                        >
                          <Terminal className="h-3 w-3" />
                          Console ({j.logLineCount})
                        </button>
                        {canOperate && (
                          <button
                            onClick={() =>
                              setConfirmState({
                                title: `Restart ${j.displayName}`,
                                description:
                                  j.status === 'RUNNING'
                                    ? `Stop running PID ${j.pid} and immediately relaunch ${j.mainClass} with the same parameters?`
                                    : `Relaunch ${j.mainClass} with the same parameters (${j.environment}${j.mode ? ` / ${j.mode}` : ''})?`,
                                confirmLabel: 'Restart',
                                action: () => runStop(() => api.restartJavaJob(j.executionId, false)),
                              })
                            }
                            className="inline-flex items-center gap-1 rounded-md border border-indigo-200 bg-indigo-50 px-2.5 py-1 text-[11px] font-medium text-indigo-700 hover:bg-indigo-100"
                          >
                            <RotateCw className="h-3 w-3" />
                            Restart
                          </button>
                        )}
                        {canOperate && j.status === 'RUNNING' && (
                          <>
                            <button
                              onClick={() =>
                                setConfirmState({
                                  title: `Stop ${j.displayName} (PID ${j.pid})`,
                                  description: 'Send graceful SIGTERM to this Java job?',
                                  confirmLabel: 'Stop',
                                  danger: true,
                                  action: () => runStop(() => api.stopJavaJob(j.executionId, false, true)),
                                })
                              }
                              className="inline-flex items-center gap-1 rounded-md border border-rose-200 bg-rose-50 px-2.5 py-1 text-[11px] font-medium text-rose-700 hover:bg-rose-100"
                            >
                              <Square className="h-3 w-3" />
                              Stop
                            </button>
                            <button
                              onClick={() =>
                                setConfirmState({
                                  title: `Force Kill ${j.displayName} (PID ${j.pid})`,
                                  description: 'Send immediate SIGKILL (destroyForcibly) and mark linked DB process stopped?',
                                  confirmLabel: 'Force Kill',
                                  danger: true,
                                  action: () => runStop(() => api.stopJavaJob(j.executionId, true, true)),
                                })
                              }
                              className="inline-flex items-center gap-1 rounded-md bg-rose-600 px-2.5 py-1 text-[11px] font-medium text-white hover:bg-rose-700"
                            >
                              <Zap className="h-3 w-3" />
                              Kill
                            </button>
                          </>
                        )}
                      </div>
                    </td>
                  </tr>
                  );
                })
              )}
            </tbody>
          </table>
        </div>
      </div>

      {/* External Host JVM Discovery */}
      <div className="rounded-xl border border-slate-200 bg-white shadow-xs">
        <div className="flex items-center justify-between border-b border-slate-100 px-5 py-3.5">
          <div className="flex items-center gap-2">
            <Radio className="h-4 w-4 text-emerald-600" />
            <h2 className="text-sm font-semibold text-slate-900">
              Discovered Host BOVASIG JVMs (Cron / CLI via ProcessHandle)
            </h2>
          </div>
          <span className="text-xs text-slate-400">{(hostQuery.data ?? []).length} detected</span>
        </div>
        <div className="overflow-x-auto">
          <table className="w-full text-left text-xs">
            <thead className="border-b border-slate-100 bg-slate-50 text-[11px] uppercase tracking-wider text-slate-500">
              <tr>
                <th className="px-4 py-2.5">PID</th>
                <th className="px-4 py-2.5">Detected Process</th>
                <th className="px-4 py-2.5">Command Line</th>
                <th className="px-4 py-2.5">Started</th>
                <th className="px-4 py-2.5 text-right">Action</th>
              </tr>
            </thead>
            <tbody className="divide-y divide-slate-100">
              {(hostQuery.data ?? []).length === 0 ? (
                <tr>
                  <td colSpan={5} className="px-4 py-6 text-center text-slate-400">
                    No external <span className="font-mono">class-bovasig.jar</span> JVMs currently detected on this host.
                  </td>
                </tr>
              ) : (
                (hostQuery.data ?? []).map((p) => (
                  <tr key={p.executionId}>
                    <td className="px-4 py-2.5 font-mono font-semibold text-slate-900">{p.pid}</td>
                    <td className="px-4 py-2.5 font-medium text-slate-800">{p.displayName}</td>
                    <td className="px-4 py-2.5 font-mono text-[11px] text-slate-500 max-w-md truncate">
                      {p.command.join(' ')}
                    </td>
                    <td className="px-4 py-2.5 font-mono text-[11px] text-slate-600">{p.startedAt}</td>
                    <td className="px-4 py-2.5 text-right">
                      {canOperate && p.pid && (
                        <button
                          onClick={() =>
                            setConfirmState({
                              title: `Stop External JVM (PID ${p.pid})`,
                              description: `Send SIGTERM to externally started BOVASIG process PID ${p.pid}?`,
                              confirmLabel: 'Stop PID',
                              danger: true,
                              action: () => runStop(() => api.stopHostJavaProcess(p.pid!, false)),
                            })
                          }
                          className="rounded-md border border-rose-200 bg-rose-50 px-2.5 py-1 text-[11px] font-medium text-rose-700 hover:bg-rose-100"
                        >
                          Stop PID
                        </button>
                      )}
                    </td>
                  </tr>
                ))
              )}
            </tbody>
          </table>
        </div>
      </div>

      {/* Start Java Job Modal */}
      {showStartModal && (
        <div className="fixed inset-0 z-50 flex items-center justify-center bg-slate-950/50 p-4">
          <div className="w-full max-w-lg rounded-xl border border-slate-200 bg-white shadow-2xl">
            <div className="flex items-center justify-between border-b border-slate-100 px-5 py-4">
              <h3 className="text-sm font-bold text-slate-900">Launch Java Job (class-bovasig.jar)</h3>
              <button onClick={() => setShowStartModal(false)} className="text-slate-400 hover:text-slate-600">
                <X className="h-4 w-4" />
              </button>
            </div>
            <div className="space-y-4 p-5 text-xs">
              <div>
                <label className="mb-1 block font-medium text-slate-700">Job</label>
                <select
                  value={selectedKey}
                  onChange={(e) => handleSelectJob(e.target.value)}
                  className="w-full rounded-lg border border-slate-300 px-3 py-2"
                >
                  {(catalogQuery.data ?? []).map((item) => (
                    <option key={item.key} value={item.key}>
                      [{item.category}] {item.displayName} ({item.mainClass})
                    </option>
                  ))}
                </select>
                {selectedCatalogItem && (
                  <p className="mt-1.5 text-[11px] text-slate-500">
                    {selectedCatalogItem.description}{' '}
                    <span className="text-slate-400">{selectedCatalogItem.notes}</span>
                  </p>
                )}
              </div>

              <div className="grid grid-cols-2 gap-3">
                <div>
                  <label className="mb-1 block font-medium text-slate-700">Environment</label>
                  <select
                    value={env}
                    onChange={(e) => setEnv(e.target.value)}
                    className="w-full rounded-lg border border-slate-300 px-3 py-2 font-mono"
                  >
                    <option value="GSIT">GSIT</option>
                    <option value="TEST">TEST</option>
                    <option value="DEV">DEV</option>
                  </select>
                </div>

                {selectedCatalogItem?.supportsMode && (
                  <div>
                    <label className="mb-1 block font-medium text-slate-700">Run Mode</label>
                    <select
                      value={mode}
                      onChange={(e) => setMode(e.target.value)}
                      className="w-full rounded-lg border border-slate-300 px-3 py-2 font-mono"
                    >
                      {selectedCatalogItem.availableModes.map((m) => (
                        <option key={m} value={m}>
                          {m}
                        </option>
                      ))}
                    </select>
                  </div>
                )}
              </div>

              {selectedCatalogItem?.supportsProcessId && (
                <div>
                  <label className="mb-1 block font-medium text-slate-700">
                    Process ID (optional — leave blank to pick next ready or auto-create)
                  </label>
                  <input
                    type="number"
                    value={processId}
                    onChange={(e) => setProcessId(e.target.value)}
                    placeholder="e.g. 90416"
                    className="w-full rounded-lg border border-slate-300 px-3 py-2 font-mono"
                  />
                </div>
              )}

              <div className="space-y-2 rounded-lg border border-slate-200 bg-slate-50 p-3">
                <label className="flex items-center gap-2 text-slate-700">
                  <input
                    type="checkbox"
                    checked={highMemory}
                    onChange={(e) => setHighMemory(e.target.checked)}
                    className="rounded border-slate-300"
                  />
                  <span>
                    High-Memory JVM (<span className="font-mono">-Xms1G -Xmx5G</span>, like{' '}
                    <span className="font-mono">javarun3.sh</span>)
                  </span>
                </label>
                {selectedCatalogItem?.prType && (
                  <label className="flex items-center gap-2 text-slate-700">
                    <input
                      type="checkbox"
                      checked={createManualDb}
                      onChange={(e) => setCreateManualDb(e.target.checked)}
                      className="rounded border-slate-300"
                    />
                    <span>
                      Auto-create manual <span className="font-mono">BV_PROCESSES</span> row (PR_TYPE=
                      {selectedCatalogItem.prType}) before launch
                    </span>
                  </label>
                )}
              </div>
            </div>
            <div className="flex justify-end gap-2 border-t border-slate-100 bg-slate-50 px-5 py-3 rounded-b-xl">
              <button
                onClick={() => setShowStartModal(false)}
                className="rounded-lg border border-slate-300 bg-white px-3.5 py-2 text-xs font-medium text-slate-700"
              >
                Cancel
              </button>
              <button
                onClick={() => startMut.mutate()}
                disabled={startMut.isPending}
                className="rounded-lg bg-indigo-600 px-4 py-2 text-xs font-semibold text-white hover:bg-indigo-500 disabled:opacity-50"
              >
                {startMut.isPending ? 'Launching...' : 'Launch Job'}
              </button>
            </div>
          </div>
        </div>
      )}

      {/* Live File Progress & Console Drawer */}
      <JobProgressDrawer
        job={inspectJob}
        initialTab={inspectTab}
        onClose={() => setInspectJob(null)}
      />

      <ConfirmModal
        open={confirmState !== null}
        title={confirmState?.title ?? ''}
        description={confirmState?.description ?? ''}
        confirmLabel={confirmState?.confirmLabel}
        danger={confirmState?.danger}
        onConfirm={() => confirmState?.action()}
        onClose={() => setConfirmState(null)}
      />
    </div>
  );
}
