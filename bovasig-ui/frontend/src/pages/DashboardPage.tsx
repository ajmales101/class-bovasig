import { useQuery } from '@tanstack/react-query';
import {
  Activity,
  AlertCircle,
  Calendar,
  CalendarClock,
  Clock,
  Cpu,
  Database,
  FileCode2,
  Layers,
  Server,
} from 'lucide-react';
import { api } from '../api/client';
import { formatEta, phaseDisplayName } from '../components/JobProgressDrawer';
import { StatusBadge } from '../components/StatusBadge';
import type { NavTab } from '../components/Layout';

interface DashboardPageProps {
  refetchInterval: number | false;
  onNavigate: (tab: NavTab) => void;
  onInspectJavaJob?: (executionId: string) => void;
}

export function DashboardPage({ refetchInterval, onNavigate, onInspectJavaJob }: DashboardPageProps) {
  const { data, isLoading, error } = useQuery({
    queryKey: ['dashboard-summary'],
    queryFn: api.dashboardSummary,
    refetchInterval,
  });

  if (isLoading) {
    return <div className="p-8 text-sm text-slate-500">Loading BOVASIG overview...</div>;
  }
  if (error || !data) {
    return (
      <div className="rounded-xl border border-rose-200 bg-rose-50 p-4 text-sm text-rose-700">
        Failed to load dashboard: {error instanceof Error ? error.message : 'Unknown error'}
      </div>
    );
  }

  const cards = [
    {
      title: 'Running DB Processes',
      value: data.runningDbProcesses,
      sub: `${data.readyDbProcesses} queued / ready for Java`,
      icon: Database,
      accent: 'text-blue-600 bg-blue-50',
      tab: 'db-jobs' as NavTab,
    },
    {
      title: 'Oracle Scheduler Jobs',
      value: `${data.runningSchedulerJobs} / ${data.totalSchedulerJobs}`,
      sub: 'Running right now',
      icon: Clock,
      accent: 'text-indigo-600 bg-indigo-50',
      tab: 'db-jobs' as NavTab,
    },
    {
      title: 'Running Java Jobs',
      value: data.runningJavaJobs + data.externalHostJavaProcesses,
      sub: `${data.runningJavaJobs} UI-managed · ${data.externalHostJavaProcesses} host JVMs`,
      icon: Server,
      accent: 'text-emerald-600 bg-emerald-50',
      tab: 'java-jobs' as NavTab,
    },
    {
      title: 'Quartz Cron Schedules',
      value: `${data.activeQuartzSchedules} / ${data.totalQuartzSchedules}`,
      sub: data.quartzInStandby ? 'Scheduler in STANDBY' : 'Active (replaces crontab)',
      icon: CalendarClock,
      accent: data.quartzInStandby ? 'text-amber-700 bg-amber-50' : 'text-violet-600 bg-violet-50',
      tab: 'scheduled-jobs' as NavTab,
    },
    {
      title: 'Processes with Errors',
      value: data.erroredDbProcessesToday,
      sub: 'In recent BV_PROCESSES window',
      icon: AlertCircle,
      accent: data.erroredDbProcessesToday > 0 ? 'text-rose-600 bg-rose-50' : 'text-slate-600 bg-slate-100',
      tab: 'db-jobs' as NavTab,
    },
  ];

  return (
    <div className="space-y-6">
      <div className="flex flex-wrap items-end justify-between gap-4">
        <div>
          <h1 className="text-xl font-bold text-slate-900">Operations Overview</h1>
          <p className="text-sm text-slate-500">
            Real-time status of Oracle EOD/Adhoc staging processes, DBMS_SCHEDULER jobs, and Java batch workers.
          </p>
        </div>
        <div className="flex items-center gap-4 rounded-xl border border-slate-200 bg-white px-4 py-2.5 text-xs shadow-xs">
          <Calendar className="h-4 w-4 text-slate-400" />
          <div>
            <span className="text-slate-400">Prev:</span>{' '}
            <span className="font-mono font-medium text-slate-700">{data.prevWorkingDay}</span>
          </div>
          <div className="h-4 w-px bg-slate-200" />
          <div>
            <span className="text-slate-400">Today:</span>{' '}
            <span className="font-mono font-semibold text-slate-900">{data.bankingDate}</span>
          </div>
          <div className="h-4 w-px bg-slate-200" />
          <div>
            <span className="text-slate-400">Next:</span>{' '}
            <span className="font-mono font-medium text-slate-700">{data.nextWorkingDay}</span>
          </div>
        </div>
      </div>

      {/* KPI Grid */}
      <div className="grid gap-4 sm:grid-cols-2 lg:grid-cols-5">
        {cards.map((c) => {
          const Icon = c.icon;
          return (
            <button
              key={c.title}
              onClick={() => onNavigate(c.tab)}
              className="flex flex-col rounded-xl border border-slate-200 bg-white p-5 text-left shadow-xs transition hover:border-indigo-300 hover:shadow-sm"
            >
              <div className="flex items-center justify-between">
                <span className="text-xs font-medium text-slate-500">{c.title}</span>
                <div className={`rounded-lg p-2 ${c.accent}`}>
                  <Icon className="h-4 w-4" />
                </div>
              </div>
              <div className="mt-3 text-2xl font-bold tabular-nums text-slate-900">{c.value}</div>
              <div className="mt-1 text-xs text-slate-500">{c.sub}</div>
            </button>
          );
        })}
      </div>

      {/* Live File Generation & Concatenation Activity */}
      {(data.activeJavaJobs ?? []).length > 0 && (
        <div className="rounded-xl border border-indigo-200 bg-white shadow-xs overflow-hidden">
          <div className="flex items-center justify-between border-b border-indigo-100 bg-indigo-50/60 px-5 py-3">
            <div className="flex items-center gap-2">
              <Activity className="h-4 w-4 text-indigo-600" />
              <h2 className="text-sm font-semibold text-slate-900">
                Live File Generation &amp; Concatenation Progress
              </h2>
            </div>
            <button
              onClick={() => onNavigate('java-jobs')}
              className="text-xs font-medium text-indigo-600 hover:text-indigo-800"
            >
              Open Java Jobs →
            </button>
          </div>
          <div className="divide-y divide-slate-100">
            {data.activeJavaJobs.map((job) => {
              const prog = job.progress;
              const pct = prog ? Math.min(100, Math.max(0, prog.overallPercent)) : job.status === 'COMPLETED' ? 100 : 0;
              const isConcat = prog?.currentPhase === 'CONCATENATION';
              return (
                <div
                  key={job.executionId}
                  className="flex flex-wrap items-center justify-between gap-4 px-5 py-3.5 text-xs hover:bg-slate-50/70"
                >
                  <div className="min-w-[220px] flex-1">
                    <div className="flex flex-wrap items-center gap-2">
                      <span className="font-semibold text-slate-900">{job.displayName}</span>
                      <StatusBadge status={job.status} />
                      {prog && (
                        <span
                          className={`inline-flex items-center gap-1 rounded-md px-2 py-0.5 text-[10px] font-semibold ${
                            isConcat
                              ? 'bg-violet-50 text-violet-700'
                              : 'bg-indigo-50 text-indigo-700'
                          }`}
                        >
                          {isConcat ? <Layers className="h-3 w-3" /> : <FileCode2 className="h-3 w-3" />}
                          {phaseDisplayName(prog.currentPhase)}
                          {prog.currentCategory ? ` · ${prog.currentCategory}` : ''}
                        </span>
                      )}
                    </div>
                    <div className="mt-1 font-mono text-[11px] text-slate-600 truncate max-w-2xl">
                      {job.status === 'RUNNING' && prog?.currentFile ? (
                        <>
                          Active file: <strong className="text-slate-900">{prog.currentFile}</strong>
                          {prog.currentTargetBatch ? (
                            <span className="text-violet-700"> → {prog.currentTargetBatch}</span>
                          ) : null}
                        </>
                      ) : (
                        prog?.statusMessage || `${job.mainClass} (${job.environment})`
                      )}
                    </div>
                  </div>

                  <div className="w-60 shrink-0">
                    <div className="flex items-center justify-between text-[11px]">
                      <span className="text-slate-500">
                        {prog?.generation && (prog.generation.completedFiles > 0 || prog.generation.totalFiles > 0)
                          ? `Gen ${prog.generation.completedFiles}${prog.generation.totalFiles > 0 ? `/${prog.generation.totalFiles}` : ''}`
                          : 'Running'}
                        {prog?.concatenation && prog.concatenation.status !== 'SKIPPED' && (prog.concatenation.completedFiles > 0 || prog.concatenation.totalFiles > 0)
                          ? ` · Concat ${prog.concatenation.completedFiles}${prog.concatenation.totalFiles > 0 ? `/${prog.concatenation.totalFiles}` : ''}`
                          : ''}
                      </span>
                      <span className="font-mono font-bold text-indigo-700">{pct.toFixed(1)}%</span>
                    </div>
                    <div className="mt-1 h-2 w-full overflow-hidden rounded-full bg-slate-100">
                      <div
                        className={`h-full rounded-full transition-all duration-300 ${
                          job.status === 'COMPLETED'
                            ? 'bg-emerald-500'
                            : job.status === 'FAILED'
                            ? 'bg-rose-500'
                            : isConcat
                            ? 'bg-violet-600'
                            : 'bg-indigo-600'
                        }`}
                        style={{ width: `${pct}%` }}
                      />
                    </div>
                    {job.status === 'RUNNING' && prog && (prog.filesPerSecond > 0 || prog.estimatedRemainingSeconds) && (
                      <div className="mt-0.5 flex justify-between font-mono text-[10px] text-slate-400">
                        <span>{prog.filesPerSecond > 0 ? `${prog.filesPerSecond.toFixed(1)} files/s` : ''}</span>
                        <span>{prog.estimatedRemainingSeconds ? `ETA ${formatEta(prog.estimatedRemainingSeconds)}` : ''}</span>
                      </div>
                    )}
                  </div>

                  <button
                    onClick={() => {
                      if (onInspectJavaJob) {
                        onInspectJavaJob(job.executionId);
                      } else {
                        onNavigate('java-jobs');
                      }
                    }}
                    className="rounded-lg border border-indigo-200 bg-indigo-50 px-3 py-1.5 text-[11px] font-semibold text-indigo-700 hover:bg-indigo-100 shrink-0"
                  >
                    Inspect Files →
                  </button>
                </div>
              );
            })}
          </div>
        </div>
      )}

      {/* Two-Column Panels */}
      <div className="grid gap-6 lg:grid-cols-5">
        {/* Active DB Processes */}
        <div className="lg:col-span-3 rounded-xl border border-slate-200 bg-white shadow-xs">
          <div className="flex items-center justify-between border-b border-slate-100 px-5 py-3.5">
            <div className="flex items-center gap-2">
              <Cpu className="h-4 w-4 text-indigo-600" />
              <h2 className="text-sm font-semibold text-slate-900">Active / Pending DB Processes (BV_PROCESSES)</h2>
            </div>
            <button
              onClick={() => onNavigate('db-jobs')}
              className="text-xs font-medium text-indigo-600 hover:text-indigo-800"
            >
              Manage all →
            </button>
          </div>
          <div className="overflow-x-auto">
            <table className="w-full text-left text-xs">
              <thead className="border-b border-slate-100 bg-slate-50/70 text-[11px] uppercase tracking-wider text-slate-500">
                <tr>
                  <th className="px-4 py-2.5">PR_ID</th>
                  <th className="px-4 py-2.5">Process</th>
                  <th className="px-4 py-2.5">Status</th>
                  <th className="px-4 py-2.5">Reason</th>
                  <th className="px-4 py-2.5">Bank Date</th>
                </tr>
              </thead>
              <tbody className="divide-y divide-slate-100">
                {data.activeProcesses.length === 0 ? (
                  <tr>
                    <td colSpan={5} className="px-4 py-8 text-center text-slate-400">
                      All processes are currently finished (status 10).
                    </td>
                  </tr>
                ) : (
                  data.activeProcesses.map((p) => (
                    <tr key={p.prId} className="hover:bg-slate-50/80">
                      <td className="px-4 py-2.5 font-mono font-semibold text-slate-800">{p.prId}</td>
                      <td className="px-4 py-2.5">
                        <div className="font-medium text-slate-900">{p.prTypeName}</div>
                        <div className="text-[11px] text-slate-400">Type {p.prType} · {p.prRunType}</div>
                      </td>
                      <td className="px-4 py-2.5">
                        <StatusBadge status={p.prStatus} label={`${p.prStatus} · ${p.prStatusLabel}`} />
                      </td>
                      <td className="px-4 py-2.5 text-slate-600">{p.prReason || '-'}</td>
                      <td className="px-4 py-2.5 font-mono text-slate-600">{p.prBankDate || '-'}</td>
                    </tr>
                  ))
                )}
              </tbody>
            </table>
          </div>
        </div>

        {/* Recent Error Logs */}
        <div className="lg:col-span-2 rounded-xl border border-slate-200 bg-white shadow-xs">
          <div className="flex items-center justify-between border-b border-slate-100 px-5 py-3.5">
            <div className="flex items-center gap-2">
              <AlertCircle className="h-4 w-4 text-rose-500" />
              <h2 className="text-sm font-semibold text-slate-900">Recent DB Errors (BV_RUN_LOG)</h2>
            </div>
          </div>
          <div className="divide-y divide-slate-100 max-h-96 overflow-y-auto">
            {data.recentErrors.length === 0 ? (
              <div className="px-5 py-8 text-center text-xs text-slate-400">No recent errors logged.</div>
            ) : (
              data.recentErrors.map((log) => (
                <div key={log.lgId} className="px-4 py-3 text-xs">
                  <div className="flex items-center justify-between gap-2">
                    <span className="font-mono font-semibold text-rose-700">
                      {log.lgProgram || 'BOVASIG'}
                    </span>
                    <span className="font-mono text-[11px] text-slate-400">{log.lgDateCreated}</span>
                  </div>
                  <p className="mt-1 text-slate-700 leading-relaxed">{log.lgDesc}</p>
                  <div className="mt-1 text-[11px] text-slate-400">
                    PR_ID: <span className="font-mono">{log.lgProces ?? '-'}</span> · By {log.lgCreatedBy || '-'}
                  </div>
                </div>
              ))
            )}
          </div>
        </div>
      </div>
    </div>
  );
}
