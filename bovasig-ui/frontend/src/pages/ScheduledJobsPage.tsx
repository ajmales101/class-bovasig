import { useEffect, useState } from 'react';
import { useMutation, useQuery, useQueryClient } from '@tanstack/react-query';
import {
  Activity,
  CalendarClock,
  Edit2,
  Pause,
  Play,
  Plus,
  RotateCw,
  ShieldAlert,
  Square,
  Trash2,
  X,
} from 'lucide-react';
import { api } from '../api/client';
import { ConfirmModal } from '../components/ConfirmModal';
import {
  JobProgressDrawer,
  phaseDisplayName,
  type InspectableJob,
} from '../components/JobProgressDrawer';
import { StatusBadge } from '../components/StatusBadge';
import type { CronValidationResult, QuartzJob } from '../types/bovasig';

interface ScheduledJobsPageProps {
  canOperate: boolean;
  canAdmin: boolean;
  defaultEnv: string;
  refetchInterval: number | false;
}

const CRON_PRESETS = [
  { label: 'Every 1 min', expr: '0 * * * * ?' },
  { label: 'Every 2 min', expr: '0 */2 * * * ?' },
  { label: 'Every 5 min', expr: '0 */5 * * * ?' },
  { label: 'Every 15 min', expr: '0 */15 * * * ?' },
  { label: 'Daily 01:00', expr: '0 0 1 * * ?' },
  { label: 'Daily 06:00', expr: '0 0 6 * * ?' },
];

export function ScheduledJobsPage({
  canOperate,
  canAdmin,
  defaultEnv,
  refetchInterval,
}: ScheduledJobsPageProps) {
  const qc = useQueryClient();
  const [banner, setBanner] = useState<{ ok: boolean; msg: string } | null>(null);

  // Edit schedule modal
  const [editJob, setEditJob] = useState<QuartzJob | null>(null);
  const [editCron, setEditCron] = useState('');
  const [editEnv, setEditEnv] = useState(defaultEnv || 'GSIT');
  const [editHighMem, setEditHighMem] = useState(false);
  const [editBlockEod, setEditBlockEod] = useState(true);
  const [editAutoRun, setEditAutoRun] = useState(true);
  const [cronPreview, setCronPreview] = useState<CronValidationResult | null>(null);

  // Create custom job modal
  const [showCreate, setShowCreate] = useState(false);
  const [newName, setNewName] = useState('');
  const [newJobKey, setNewJobKey] = useState('corona-files');
  const [newCron, setNewCron] = useState('0 0 2 * * ?');
  const [newEnv, setNewEnv] = useState(defaultEnv || 'GSIT');
  const [newMode, setNewMode] = useState('');
  const [newHighMem, setNewHighMem] = useState(false);
  const [newBlockEod, setNewBlockEod] = useState(true);
  const [newStartPaused, setNewStartPaused] = useState(true);
  const [newCronPreview, setNewCronPreview] = useState<CronValidationResult | null>(null);

  // Live Progress & Console drawer for active execution
  const [inspectJob, setInspectJob] = useState<InspectableJob | null>(null);

  const [confirmState, setConfirmState] = useState<{
    title: string;
    description: string;
    confirmLabel: string;
    danger?: boolean;
    action: () => Promise<void>;
  } | null>(null);

  const statusQuery = useQuery({
    queryKey: ['quartz-status'],
    queryFn: api.getQuartzStatus,
    refetchInterval,
  });

  const catalogQuery = useQuery({
    queryKey: ['java-catalog'],
    queryFn: api.getJavaCatalog,
  });

  useEffect(() => {
    if (!editJob || !editCron.trim()) {
      setCronPreview(null);
      return;
    }
    const timer = setTimeout(() => {
      api.validateCron(editCron).then(setCronPreview).catch(() => setCronPreview(null));
    }, 250);
    return () => clearTimeout(timer);
  }, [editJob, editCron]);

  useEffect(() => {
    if (!showCreate || !newCron.trim()) {
      setNewCronPreview(null);
      return;
    }
    const timer = setTimeout(() => {
      api.validateCron(newCron).then(setNewCronPreview).catch(() => setNewCronPreview(null));
    }, 250);
    return () => clearTimeout(timer);
  }, [showCreate, newCron]);

  const runAction = async (fn: () => Promise<{ success: boolean; message: string }>) => {
    try {
      const res = await fn();
      setBanner({ ok: res.success, msg: res.message });
      qc.invalidateQueries({ queryKey: ['quartz-status'] });
      qc.invalidateQueries({ queryKey: ['java-jobs'] });
      qc.invalidateQueries({ queryKey: ['dashboard-summary'] });
    } catch (err) {
      setBanner({ ok: false, msg: err instanceof Error ? err.message : 'Action failed' });
    } finally {
      setConfirmState(null);
    }
  };

  const rescheduleMut = useMutation({
    mutationFn: () =>
      api.rescheduleQuartzJob(editJob!.jobName, {
        cronExpression: editCron,
        environment: editEnv,
        highMemory: editHighMem,
        blockDuringEod: editBlockEod,
        autoRunEnabled: editAutoRun,
      }),
    onSuccess: (res) => {
      setBanner({ ok: res.success, msg: res.message });
      if (res.success) {
        setEditJob(null);
        qc.invalidateQueries({ queryKey: ['quartz-status'] });
      }
    },
    onError: (err) => setBanner({ ok: false, msg: err instanceof Error ? err.message : 'Failed' }),
  });

  const createMut = useMutation({
    mutationFn: () =>
      api.createQuartzJob({
        jobName: newName,
        jobKey: newJobKey,
        cronExpression: newCron,
        environment: newEnv,
        mode: newMode || null,
        highMemory: newHighMem,
        blockDuringEod: newBlockEod,
        startPaused: newStartPaused,
      }),
    onSuccess: (res) => {
      setBanner({ ok: res.success, msg: res.message });
      if (res.success) {
        setShowCreate(false);
        setNewName('');
        qc.invalidateQueries({ queryKey: ['quartz-status'] });
        qc.invalidateQueries({ queryKey: ['dashboard-summary'] });
      }
    },
    onError: (err) => setBanner({ ok: false, msg: err instanceof Error ? err.message : 'Failed' }),
  });

  const status = statusQuery.data;
  const selectedNewCatalog = (catalogQuery.data ?? []).find((c) => c.key === newJobKey);

  return (
    <div className="space-y-6">
      <div className="flex flex-wrap items-center justify-between gap-4">
        <div>
          <h1 className="text-xl font-bold text-slate-900">Scheduled Jobs (Quartz Scheduler)</h1>
          <p className="text-sm text-slate-500">
            Replaces Linux <span className="font-mono">EOD_Cron.sh</span> and{' '}
            <span className="font-mono">XmlBov_Adhoc_Cron.sh</span> with atomic non-overlapping Quartz triggers &amp; EOD/Adhoc mutual exclusion.
          </p>
        </div>
        <div className="flex flex-wrap items-center gap-2">
          {canOperate && (
            <>
              <button
                onClick={() =>
                  setConfirmState({
                    title: 'Enable All Automatic Quartz Schedules',
                    description:
                      'Resume all registered Quartz cron triggers so they begin running automatically on schedule? Make sure old Linux crontab entries are disabled first.',
                    confirmLabel: 'Enable All Auto-Run',
                    action: () => runAction(() => api.resumeAllQuartzJobs()),
                  })
                }
                className="inline-flex items-center gap-1.5 rounded-lg border border-emerald-200 bg-emerald-50 px-3 py-2 text-xs font-semibold text-emerald-700 hover:bg-emerald-100"
              >
                <Play className="h-3.5 w-3.5" />
                Enable All Auto-Run
              </button>
              <button
                onClick={() => runAction(() => api.pauseAllQuartzJobs())}
                className="inline-flex items-center gap-1.5 rounded-lg border border-slate-200 bg-white px-3 py-2 text-xs font-semibold text-slate-700 hover:bg-slate-50"
              >
                <Pause className="h-3.5 w-3.5" />
                Pause All
              </button>
            </>
          )}
          {canAdmin && status && (
            <button
              onClick={() =>
                setConfirmState({
                  title: status.inStandbyMode ? 'Resume Quartz Scheduler' : 'Pause All Schedules (Standby)',
                  description: status.inStandbyMode
                    ? 'Bring BOVASIG_SCHEDULER out of standby so active cron triggers resume firing?'
                    : 'Put BOVASIG_SCHEDULER in STANDBY mode (suspends all automatic cron firing during maintenance)?',
                  confirmLabel: status.inStandbyMode ? 'Resume Scheduler' : 'Enter Standby',
                  danger: !status.inStandbyMode,
                  action: () => runAction(() => api.setQuartzStandby(!status.inStandbyMode)),
                })
              }
              className={`inline-flex items-center gap-1.5 rounded-lg border px-3.5 py-2 text-xs font-semibold ${
                status.inStandbyMode
                  ? 'border-emerald-200 bg-emerald-50 text-emerald-700 hover:bg-emerald-100'
                  : 'border-amber-200 bg-amber-50 text-amber-800 hover:bg-amber-100'
              }`}
            >
              {status.inStandbyMode ? <Play className="h-3.5 w-3.5" /> : <Pause className="h-3.5 w-3.5" />}
              {status.inStandbyMode ? 'Resume Scheduler' : 'Global Standby'}
            </button>
          )}
          {canAdmin && (
            <button
              onClick={() => setShowCreate(true)}
              className="inline-flex items-center gap-1.5 rounded-lg bg-slate-900 px-3.5 py-2 text-xs font-semibold text-white hover:bg-slate-800"
            >
              <Plus className="h-4 w-4" />
              Add Schedule
            </button>
          )}
        </div>
      </div>

      {/* Scheduler Health Banner */}
      {status && (
        <div className="grid gap-4 sm:grid-cols-3">
          <div className="rounded-xl border border-slate-200 bg-white p-4 shadow-xs">
            <div className="text-xs font-medium text-slate-500">Scheduler Engine</div>
            <div className="mt-2 flex items-center justify-between">
              <span className="font-mono text-sm font-bold text-slate-900">{status.schedulerName}</span>
              <StatusBadge status={status.inStandbyMode ? 'STANDBY' : 'ACTIVE'} />
            </div>
            <div className="mt-1 text-[11px] text-slate-400">
              {status.runningQuartzJobs} running · {status.totalQuartzJobs} registered schedules
            </div>
          </div>

          <div className="rounded-xl border border-slate-200 bg-white p-4 shadow-xs">
            <div className="text-xs font-medium text-slate-500">EOD ↔ Adhoc Mutex Guard</div>
            <div className="mt-2 flex items-center justify-between">
              <span className="text-sm font-semibold text-slate-900">
                {status.eodMutexActive ? 'EOD Active — Adhoc Blocked' : 'Clear — Adhoc Allowed'}
              </span>
              <StatusBadge status={status.eodMutexActive ? 'BLOCKED' : 'NORMAL'} />
            </div>
            <div className="mt-1 text-[11px] text-slate-400">
              Prevents STG_* collisions between EOD_PROCESS_HANDLER and adhoc pollers
            </div>
          </div>

          <div className="rounded-xl border border-slate-200 bg-white p-4 shadow-xs">
            <div className="flex items-center justify-between text-xs font-medium text-slate-500">
              <span className="flex items-center gap-1.5">
                <ShieldAlert className="h-3.5 w-3.5 text-indigo-500" />
                Auto-Start on Boot
              </span>
              <StatusBadge status={status.autoStartOnBoot ? 'ENABLED' : 'PAUSED'} />
            </div>
            <div className="mt-2 text-xs text-slate-700 leading-relaxed">
              Configured via <span className="font-mono">bovasig.quartz.auto-start-schedules</span> (env{' '}
              <span className="font-mono">BOVASIG_QUARTZ_AUTO_START</span>) in{' '}
              <span className="font-mono">application.yml</span>. Toggle live per job or via <strong>Enable All Auto-Run</strong> above.
            </div>
          </div>
        </div>
      )}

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

      {/* Quartz Jobs Table */}
      <div className="overflow-x-auto rounded-xl border border-slate-200 bg-white shadow-xs">
        <table className="w-full text-left text-xs">
          <thead className="border-b border-slate-100 bg-slate-50 text-[11px] uppercase tracking-wider text-slate-500">
            <tr>
              <th className="px-4 py-3">Scheduled Job</th>
              <th className="px-4 py-3">Cron &amp; Schedule State</th>
              <th className="px-4 py-3">Last Execution &amp; Counters</th>
              <th className="px-4 py-3">Next / Prev Fire</th>
              <th className="px-4 py-3 text-right">Controls</th>
            </tr>
          </thead>
          <tbody className="divide-y divide-slate-100">
            {(status?.jobs ?? []).map((job) => (
              <tr key={job.jobName} className="hover:bg-slate-50/70">
                <td className="px-4 py-3">
                  <div className="flex items-center gap-2">
                    <CalendarClock className="h-3.5 w-3.5 text-indigo-500 shrink-0" />
                    <span className="font-mono font-semibold text-slate-900">{job.jobName}</span>
                  </div>
                  <div className="mt-0.5 text-slate-700">
                    {job.displayName}{' '}
                    <span className="font-mono text-[11px] text-slate-400">
                      ({job.environment}
                      {job.mode ? ` · ${job.mode}` : ''}
                      {job.highMemory ? ' · 5GB' : ''})
                    </span>
                  </div>
                  <div className="mt-1 flex flex-wrap items-center gap-1.5 text-[10px]">
                    <span className="rounded bg-slate-100 px-1.5 py-0.5 font-mono text-slate-600">
                      Replaces: {job.replacesCronScript}
                    </span>
                    {job.blockDuringEod && (
                      <span className="rounded bg-indigo-50 px-1.5 py-0.5 font-medium text-indigo-700">
                        EOD Mutex
                      </span>
                    )}
                  </div>
                </td>
                <td className="px-4 py-3">
                  <div className="flex items-center gap-2">
                    <StatusBadge
                      status={job.running ? 'RUNNING' : job.triggerState}
                      label={job.running ? 'RUNNING' : job.triggerState === 'NORMAL' ? 'ACTIVE' : job.triggerState}
                    />
                  </div>
                  <div className="mt-1 font-mono text-[11px] font-semibold text-slate-700">
                    {job.cronExpression}
                  </div>
                  {job.activePid && (
                    <div className="font-mono text-[10px] text-blue-600">
                      PID {job.activePid} · exec {job.activeExecutionId}
                    </div>
                  )}
                  {job.running && job.activeProgress && (
                    <div className="mt-1.5 w-44">
                      <div className="flex items-center justify-between text-[10px] font-semibold text-indigo-700">
                        <span>{phaseDisplayName(job.activeProgress.currentPhase)}</span>
                        <span className="font-mono">{job.activeProgress.overallPercent.toFixed(0)}%</span>
                      </div>
                      <div className="mt-0.5 h-1.5 w-full overflow-hidden rounded-full bg-slate-100">
                        <div
                          className="h-full rounded-full bg-indigo-600 transition-all duration-300"
                          style={{ width: `${Math.min(100, Math.max(0, job.activeProgress.overallPercent))}%` }}
                        />
                      </div>
                      {job.activeProgress.currentFile && (
                        <div className="mt-0.5 truncate font-mono text-[10px] text-slate-500" title={job.activeProgress.currentFile}>
                          {job.activeProgress.currentFile}
                        </div>
                      )}
                    </div>
                  )}
                </td>
                <td className="px-4 py-3">
                  <div className="flex items-center gap-2">
                    <StatusBadge status={job.lastStatus} />
                    <span className="font-mono text-[11px] text-slate-500">
                      R:{job.runCount} · S:{job.skipCount} · F:{job.failureCount}
                    </span>
                  </div>
                  <div className="mt-1 text-[11px] text-slate-500 max-w-xs truncate" title={job.lastMessage}>
                    {job.lastMessage}
                  </div>
                </td>
                <td className="px-4 py-3 font-mono text-[11px] text-slate-600">
                  <div>Next: {job.nextFireTime || 'Paused'}</div>
                  <div className="text-slate-400">Prev: {job.previousFireTime || '-'}</div>
                </td>
                <td className="px-4 py-3 text-right">
                  <div className="inline-flex flex-wrap justify-end gap-1.5">
                    {job.activeExecutionId && (
                      <button
                        onClick={() =>
                          setInspectJob({
                            executionId: job.activeExecutionId!,
                            displayName: job.jobName,
                            mainClass: job.mainClass,
                            pid: job.activePid,
                            status: job.running ? 'RUNNING' : job.lastStatus,
                            environment: job.environment,
                            mode: job.mode,
                          })
                        }
                        className="inline-flex items-center gap-1 rounded-md border border-indigo-200 bg-indigo-50 px-2 py-1 text-[11px] font-medium text-indigo-700 hover:bg-indigo-100"
                      >
                        <Activity className="h-3 w-3" />
                        Progress / Logs
                      </button>
                    )}

                    {canOperate && !job.running && (
                      <button
                        onClick={() => runAction(() => api.triggerQuartzJob(job.jobName))}
                        className="inline-flex items-center gap-1 rounded-md border border-emerald-200 bg-emerald-50 px-2.5 py-1 text-[11px] font-medium text-emerald-700 hover:bg-emerald-100"
                        title="Start immediately"
                      >
                        <Play className="h-3 w-3" />
                        Start
                      </button>
                    )}

                    {canOperate && job.running && (
                      <button
                        onClick={() =>
                          setConfirmState({
                            title: `Stop ${job.jobName}`,
                            description: `Interrupt Quartz job ${job.jobName} and terminate its running Java subprocess?`,
                            confirmLabel: 'Stop',
                            danger: true,
                            action: () => runAction(() => api.stopQuartzJob(job.jobName, false)),
                          })
                        }
                        className="inline-flex items-center gap-1 rounded-md border border-rose-200 bg-rose-50 px-2.5 py-1 text-[11px] font-medium text-rose-700 hover:bg-rose-100"
                      >
                        <Square className="h-3 w-3" />
                        Stop
                      </button>
                    )}

                    {canOperate && (
                      <button
                        onClick={() =>
                          setConfirmState({
                            title: `Restart ${job.jobName}`,
                            description: job.running
                              ? `Stop the running execution of ${job.jobName} and immediately start a fresh run?`
                              : `Trigger a fresh run of ${job.jobName} right now?`,
                            confirmLabel: 'Restart',
                            action: () => runAction(() => api.restartQuartzJob(job.jobName, false)),
                          })
                        }
                        className="inline-flex items-center gap-1 rounded-md border border-indigo-200 bg-indigo-50 px-2.5 py-1 text-[11px] font-medium text-indigo-700 hover:bg-indigo-100"
                      >
                        <RotateCw className="h-3 w-3" />
                        Restart
                      </button>
                    )}

                    {canOperate && (
                      <button
                        onClick={() =>
                          runAction(() =>
                            job.triggerState === 'PAUSED'
                              ? api.resumeQuartzJob(job.jobName)
                              : api.pauseQuartzJob(job.jobName)
                          )
                        }
                        className="inline-flex items-center gap-1 rounded-md border border-slate-200 bg-white px-2.5 py-1 text-[11px] font-medium text-slate-700 hover:bg-slate-50"
                      >
                        {job.triggerState === 'PAUSED' ? (
                          <>
                            <Play className="h-3 w-3 text-emerald-600" />
                            Resume
                          </>
                        ) : (
                          <>
                            <Pause className="h-3 w-3 text-amber-600" />
                            Pause
                          </>
                        )}
                      </button>
                    )}

                    {canAdmin && (
                      <button
                        onClick={() => {
                          setEditJob(job);
                          setEditCron(job.cronExpression);
                          setEditEnv(job.environment);
                          setEditHighMem(job.highMemory);
                          setEditBlockEod(job.blockDuringEod);
                          setEditAutoRun(job.triggerState !== 'PAUSED');
                        }}
                        className="rounded-md border border-slate-200 bg-white p-1.5 text-slate-600 hover:bg-slate-50"
                        title="Edit Cron Schedule"
                      >
                        <Edit2 className="h-3.5 w-3.5" />
                      </button>
                    )}

                    {canAdmin && job.replacesCronScript === 'Custom UI schedule' && (
                      <button
                        onClick={() =>
                          setConfirmState({
                            title: `Delete ${job.jobName}`,
                            description: `Permanently remove custom Quartz schedule ${job.jobName}?`,
                            confirmLabel: 'Delete',
                            danger: true,
                            action: () => runAction(() => api.deleteQuartzJob(job.jobName)),
                          })
                        }
                        className="rounded-md border border-rose-200 bg-white p-1.5 text-rose-600 hover:bg-rose-50"
                        title="Delete Custom Schedule"
                      >
                        <Trash2 className="h-3.5 w-3.5" />
                      </button>
                    )}
                  </div>
                </td>
              </tr>
            ))}
          </tbody>
        </table>
      </div>

      {/* Edit Schedule Modal */}
      {editJob && (
        <div className="fixed inset-0 z-50 flex items-center justify-center bg-slate-950/50 p-4">
          <div className="w-full max-w-lg rounded-xl border border-slate-200 bg-white shadow-2xl">
            <div className="flex items-center justify-between border-b border-slate-100 px-5 py-4">
              <h3 className="text-sm font-bold text-slate-900">Edit Schedule · {editJob.jobName}</h3>
              <button onClick={() => setEditJob(null)} className="text-slate-400 hover:text-slate-600">
                <X className="h-4 w-4" />
              </button>
            </div>
            <div className="space-y-4 p-5 text-xs">
              <div>
                <label className="mb-1 block font-medium text-slate-700">
                  Quartz Cron Expression (6 fields: sec min hr dom mon dow)
                </label>
                <input
                  type="text"
                  value={editCron}
                  onChange={(e) => setEditCron(e.target.value)}
                  className="w-full rounded-lg border border-slate-300 px-3 py-2 font-mono"
                />
                <div className="mt-2 flex flex-wrap gap-1.5">
                  {CRON_PRESETS.map((p) => (
                    <button
                      key={p.expr}
                      type="button"
                      onClick={() => setEditCron(p.expr)}
                      className="rounded border border-slate-200 bg-slate-50 px-2 py-0.5 text-[11px] text-slate-600 hover:bg-slate-100"
                    >
                      {p.label}
                    </button>
                  ))}
                </div>
                {cronPreview && (
                  <div
                    className={`mt-2 rounded-lg border p-2.5 font-mono text-[11px] ${
                      cronPreview.valid
                        ? 'border-emerald-200 bg-emerald-50 text-emerald-800'
                        : 'border-rose-200 bg-rose-50 text-rose-700'
                    }`}
                  >
                    {cronPreview.valid ? (
                      <>
                        <div className="font-semibold">Valid Quartz cron · Next 5 runs:</div>
                        {cronPreview.nextFireTimes.map((t) => (
                          <div key={t}>• {t}</div>
                        ))}
                      </>
                    ) : (
                      <div>Invalid cron: {cronPreview.error}</div>
                    )}
                  </div>
                )}
              </div>

              <div className="grid grid-cols-2 gap-3">
                <div>
                  <label className="mb-1 block font-medium text-slate-700">Environment</label>
                  <select
                    value={editEnv}
                    onChange={(e) => setEditEnv(e.target.value)}
                    className="w-full rounded-lg border border-slate-300 px-3 py-2 font-mono"
                  >
                    <option value="GSIT">GSIT</option>
                    <option value="TEST">TEST</option>
                    <option value="DEV">DEV</option>
                  </select>
                </div>
              </div>

              <div className="space-y-2 rounded-lg border border-slate-200 bg-slate-50 p-3">
                <label className="flex items-center gap-2 font-medium text-slate-900">
                  <input
                    type="checkbox"
                    checked={editAutoRun}
                    onChange={(e) => setEditAutoRun(e.target.checked)}
                  />
                  Auto-Run on cron schedule (uncheck to keep trigger PAUSED)
                </label>
                <label className="flex items-center gap-2 text-slate-700">
                  <input
                    type="checkbox"
                    checked={editBlockEod}
                    onChange={(e) => setEditBlockEod(e.target.checked)}
                  />
                  Skip execution automatically while <span className="font-mono">EOD_PROCESS_HANDLER</span> is running
                </label>
                <label className="flex items-center gap-2 text-slate-700">
                  <input
                    type="checkbox"
                    checked={editHighMem}
                    onChange={(e) => setEditHighMem(e.target.checked)}
                  />
                  Use High-Memory JVM (<span className="font-mono">-Xms1G -Xmx5G</span>)
                </label>
              </div>
            </div>
            <div className="flex justify-end gap-2 border-t border-slate-100 bg-slate-50 px-5 py-3 rounded-b-xl">
              <button
                onClick={() => setEditJob(null)}
                className="rounded-lg border border-slate-300 bg-white px-3.5 py-2 text-xs font-medium text-slate-700"
              >
                Cancel
              </button>
              <button
                onClick={() => rescheduleMut.mutate()}
                disabled={rescheduleMut.isPending || cronPreview?.valid === false}
                className="rounded-lg bg-slate-900 px-4 py-2 text-xs font-semibold text-white hover:bg-slate-800 disabled:opacity-50"
              >
                Save Schedule
              </button>
            </div>
          </div>
        </div>
      )}

      {/* Create Custom Schedule Modal */}
      {showCreate && (
        <div className="fixed inset-0 z-50 flex items-center justify-center bg-slate-950/50 p-4">
          <div className="w-full max-w-lg rounded-xl border border-slate-200 bg-white shadow-2xl">
            <div className="flex items-center justify-between border-b border-slate-100 px-5 py-4">
              <h3 className="text-sm font-bold text-slate-900">Add Quartz Scheduled Job</h3>
              <button onClick={() => setShowCreate(false)} className="text-slate-400 hover:text-slate-600">
                <X className="h-4 w-4" />
              </button>
            </div>
            <div className="space-y-3 p-5 text-xs">
              <div className="grid grid-cols-2 gap-3">
                <div>
                  <label className="mb-1 block font-medium text-slate-700">Schedule Name</label>
                  <input
                    type="text"
                    value={newName}
                    onChange={(e) => setNewName(e.target.value)}
                    placeholder="e.g. NIGHTLY_CORONA_JOB"
                    className="w-full rounded-lg border border-slate-300 px-3 py-2 font-mono"
                  />
                </div>
                <div>
                  <label className="mb-1 block font-medium text-slate-700">Environment</label>
                  <select
                    value={newEnv}
                    onChange={(e) => setNewEnv(e.target.value)}
                    className="w-full rounded-lg border border-slate-300 px-3 py-2 font-mono"
                  >
                    <option value="GSIT">GSIT</option>
                    <option value="TEST">TEST</option>
                    <option value="DEV">DEV</option>
                  </select>
                </div>
              </div>

              <div>
                <label className="mb-1 block font-medium text-slate-700">Java Job to Run</label>
                <select
                  value={newJobKey}
                  onChange={(e) => {
                    setNewJobKey(e.target.value);
                    const found = (catalogQuery.data ?? []).find((c) => c.key === e.target.value);
                    setNewMode(found?.availableModes[0] ?? '');
                    setNewHighMem(found?.highMemoryDefault ?? false);
                  }}
                  className="w-full rounded-lg border border-slate-300 px-3 py-2"
                >
                  {(catalogQuery.data ?? []).map((c) => (
                    <option key={c.key} value={c.key}>
                      [{c.category}] {c.displayName} ({c.mainClass})
                    </option>
                  ))}
                </select>
              </div>

              {selectedNewCatalog?.supportsMode && (
                <div>
                  <label className="mb-1 block font-medium text-slate-700">Mode</label>
                  <select
                    value={newMode}
                    onChange={(e) => setNewMode(e.target.value)}
                    className="w-full rounded-lg border border-slate-300 px-3 py-2 font-mono"
                  >
                    {selectedNewCatalog.availableModes.map((m) => (
                      <option key={m} value={m}>
                        {m}
                      </option>
                    ))}
                  </select>
                </div>
              )}

              <div>
                <label className="mb-1 block font-medium text-slate-700">Quartz Cron Expression</label>
                <input
                  type="text"
                  value={newCron}
                  onChange={(e) => setNewCron(e.target.value)}
                  className="w-full rounded-lg border border-slate-300 px-3 py-2 font-mono"
                />
                {newCronPreview && (
                  <div
                    className={`mt-1.5 rounded-lg border p-2 font-mono text-[11px] ${
                      newCronPreview.valid
                        ? 'border-emerald-200 bg-emerald-50 text-emerald-800'
                        : 'border-rose-200 bg-rose-50 text-rose-700'
                    }`}
                  >
                    {newCronPreview.valid
                      ? `Next run: ${newCronPreview.nextFireTimes[0] ?? '-'}`
                      : `Invalid: ${newCronPreview.error}`}
                  </div>
                )}
              </div>

              <div className="space-y-1.5 rounded-lg border border-slate-200 bg-slate-50 p-3">
                <label className="flex items-center gap-2 text-slate-700">
                  <input
                    type="checkbox"
                    checked={newBlockEod}
                    onChange={(e) => setNewBlockEod(e.target.checked)}
                  />
                  Skip while EOD is running (EOD Mutex)
                </label>
                <label className="flex items-center gap-2 text-slate-700">
                  <input
                    type="checkbox"
                    checked={newHighMem}
                    onChange={(e) => setNewHighMem(e.target.checked)}
                  />
                  High-Memory JVM (-Xms1G -Xmx5G)
                </label>
                <label className="flex items-center gap-2 text-slate-700">
                  <input
                    type="checkbox"
                    checked={newStartPaused}
                    onChange={(e) => setNewStartPaused(e.target.checked)}
                  />
                  Create in PAUSED state
                </label>
              </div>
            </div>
            <div className="flex justify-end gap-2 border-t border-slate-100 bg-slate-50 px-5 py-3 rounded-b-xl">
              <button
                onClick={() => setShowCreate(false)}
                className="rounded-lg border border-slate-300 bg-white px-3.5 py-2 text-xs font-medium text-slate-700"
              >
                Cancel
              </button>
              <button
                onClick={() => createMut.mutate()}
                disabled={createMut.isPending || !newName.trim() || newCronPreview?.valid === false}
                className="rounded-lg bg-slate-900 px-4 py-2 text-xs font-semibold text-white hover:bg-slate-800 disabled:opacity-50"
              >
                Create Schedule
              </button>
            </div>
          </div>
        </div>
      )}

      {/* Live Progress & Console Drawer */}
      <JobProgressDrawer
        job={inspectJob}
        initialTab="progress"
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
