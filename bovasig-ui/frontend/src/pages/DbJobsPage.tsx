import { useState } from 'react';
import { useMutation, useQuery, useQueryClient } from '@tanstack/react-query';
import {
  FileText,
  History,
  Play,
  Plus,
  Power,
  RotateCcw,
  Search,
  Square,
  X,
} from 'lucide-react';
import { api } from '../api/client';
import { ConfirmModal } from '../components/ConfirmModal';
import { StatusBadge } from '../components/StatusBadge';
import type { DbProcess, SchedulerJob } from '../types/bovasig';

interface DbJobsPageProps {
  canOperate: boolean;
  refetchInterval: number | false;
}

const PROCESS_TYPES = [
  { value: 1, label: '1 · CASA Statements (XmlBOV)' },
  { value: 3, label: '3 · Loan Statements' },
  { value: 4, label: '4 · CORONA Files' },
  { value: 5, label: '5 · COR91 Forward Bank' },
  { value: 6, label: '6 · COR90 Forward Customer' },
  { value: 7, label: '7 · COR92 Forward MTM' },
  { value: 8, label: '8 · COR89 Forward New/Utilized' },
  { value: 9, label: '9 · COR93 Forward Collateral' },
  { value: 10, label: '10 · SOF / Fee Reports' },
  { value: 11, label: '11 · COR83 Utility Payments' },
  { value: 12, label: '12 · COR31 Audit SI Activity' },
  { value: 14, label: '14 · VAT Invoicing' },
  { value: 20, label: '20 · SOF / Fee Reports (EOY)' },
];

export function DbJobsPage({ canOperate, refetchInterval }: DbJobsPageProps) {
  const qc = useQueryClient();
  const [subTab, setSubTab] = useState<'processes' | 'scheduler' | 'online'>('processes');
  const [search, setSearch] = useState('');
  const [filterType, setFilterType] = useState('');
  const [filterStatus, setFilterStatus] = useState('');
  const [banner, setBanner] = useState<{ ok: boolean; msg: string } | null>(null);

  // Drawers & Modals
  const [selectedProcess, setSelectedProcess] = useState<DbProcess | null>(null);
  const [selectedSchedHistory, setSelectedSchedHistory] = useState<string | null>(null);
  const [showNewModal, setShowNewModal] = useState(false);
  const [newPrType, setNewPrType] = useState(4);
  const [newBankDate, setNewBankDate] = useState('');
  const [newBranch, setNewBranch] = useState('301');
  const [newReason, setNewReason] = useState('MANUAL');
  const [newContAdhoc, setNewContAdhoc] = useState('');

  const [confirmState, setConfirmState] = useState<{
    title: string;
    description: string;
    confirmLabel: string;
    danger?: boolean;
    action: () => Promise<void>;
  } | null>(null);

  const processesQuery = useQuery({
    queryKey: ['db-processes', filterType, filterStatus, search],
    queryFn: () =>
      api.listProcesses({
        prType: filterType || undefined,
        prStatus: filterStatus || undefined,
        search: search || undefined,
      }),
    refetchInterval,
  });

  const schedulerQuery = useQuery({
    queryKey: ['db-scheduler-jobs'],
    queryFn: api.listSchedulerJobs,
    refetchInterval,
  });

  const onlineLogsQuery = useQuery({
    queryKey: ['db-online-logs'],
    queryFn: api.getOnlineLogs,
    enabled: subTab === 'online',
    refetchInterval: subTab === 'online' ? refetchInterval : false,
  });

  const processLogsQuery = useQuery({
    queryKey: ['db-process-logs', selectedProcess?.prId],
    queryFn: () => api.getProcessLogs(selectedProcess!.prId),
    enabled: selectedProcess !== null,
  });

  const schedHistoryQuery = useQuery({
    queryKey: ['db-scheduler-history', selectedSchedHistory],
    queryFn: () => api.getSchedulerHistory(selectedSchedHistory!),
    enabled: selectedSchedHistory !== null,
  });

  const createManualMut = useMutation({
    mutationFn: () =>
      api.createManualProcess({
        prType: newPrType,
        bankDate: newBankDate || undefined,
        branch: newBranch || undefined,
        reason: newReason || 'MANUAL',
        runType: 'MANUALY',
        contAdhoc: newContAdhoc || undefined,
      }),
    onSuccess: (res) => {
      setBanner({ ok: res.success, msg: res.message });
      if (res.success) {
        setShowNewModal(false);
        qc.invalidateQueries({ queryKey: ['db-processes'] });
        qc.invalidateQueries({ queryKey: ['dashboard-summary'] });
      }
    },
    onError: (err) => setBanner({ ok: false, msg: err instanceof Error ? err.message : 'Failed' }),
  });

  const runAction = async (fn: () => Promise<{ success: boolean; message: string }>) => {
    try {
      const res = await fn();
      setBanner({ ok: res.success, msg: res.message });
      qc.invalidateQueries({ queryKey: ['db-processes'] });
      qc.invalidateQueries({ queryKey: ['db-scheduler-jobs'] });
      qc.invalidateQueries({ queryKey: ['dashboard-summary'] });
    } catch (err) {
      setBanner({ ok: false, msg: err instanceof Error ? err.message : 'Operation failed' });
    } finally {
      setConfirmState(null);
    }
  };

  return (
    <div className="space-y-5">
      <div className="flex flex-wrap items-center justify-between gap-4">
        <div>
          <h1 className="text-xl font-bold text-slate-900">DB Jobs &amp; Process Status</h1>
          <p className="text-sm text-slate-500">
            Monitor <span className="font-mono">BV_PROCESSES</span> lifecycle, inspect{' '}
            <span className="font-mono">BV_RUN_LOG</span>, and control Oracle{' '}
            <span className="font-mono">DBMS_SCHEDULER</span> jobs.
          </p>
        </div>
        {canOperate && subTab === 'processes' && (
          <button
            onClick={() => setShowNewModal(true)}
            className="inline-flex items-center gap-1.5 rounded-lg bg-slate-900 px-3.5 py-2 text-xs font-semibold text-white hover:bg-slate-800"
          >
            <Plus className="h-4 w-4" />
            New Manual DB Process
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

      {/* Sub-navigation */}
      <div className="flex gap-2 border-b border-slate-200">
        {[
          { id: 'processes', label: `BV_PROCESSES (${processesQuery.data?.length ?? 0})` },
          { id: 'scheduler', label: `Oracle DBMS_SCHEDULER (${schedulerQuery.data?.length ?? 0})` },
          { id: 'online', label: 'Online Enrichment Logs' },
        ].map((t) => (
          <button
            key={t.id}
            onClick={() => setSubTab(t.id as typeof subTab)}
            className={`border-b-2 px-4 py-2.5 text-xs font-semibold transition ${
              subTab === t.id
                ? 'border-indigo-600 text-indigo-700'
                : 'border-transparent text-slate-500 hover:text-slate-800'
            }`}
          >
            {t.label}
          </button>
        ))}
      </div>

      {/* TAB 1: BV_PROCESSES */}
      {subTab === 'processes' && (
        <div className="space-y-4">
          <div className="flex flex-wrap gap-3">
            <div className="relative flex-1 min-w-56">
              <Search className="pointer-events-none absolute left-3 top-2.5 h-4 w-4 text-slate-400" />
              <input
                type="text"
                value={search}
                onChange={(e) => setSearch(e.target.value)}
                placeholder="Search PR_ID, reason, user, adhoc account..."
                className="w-full rounded-lg border border-slate-200 bg-white py-2 pl-9 pr-3 text-xs focus:border-indigo-500 focus:outline-none"
              />
            </div>
            <select
              value={filterType}
              onChange={(e) => setFilterType(e.target.value)}
              className="rounded-lg border border-slate-200 bg-white px-3 py-2 text-xs text-slate-700"
            >
              <option value="">All Process Types</option>
              {PROCESS_TYPES.map((pt) => (
                <option key={pt.value} value={pt.value}>
                  {pt.label}
                </option>
              ))}
            </select>
            <select
              value={filterStatus}
              onChange={(e) => setFilterStatus(e.target.value)}
              className="rounded-lg border border-slate-200 bg-white px-3 py-2 text-xs text-slate-700"
            >
              <option value="">All Statuses</option>
              <option value="1">1 · Initiated</option>
              <option value="2">2 · DB Preparing</option>
              <option value="3">3 · Ready for Java</option>
              <option value="4">4 · Generating Files</option>
              <option value="10">10 · Finished</option>
            </select>
          </div>

          <div className="overflow-x-auto rounded-xl border border-slate-200 bg-white shadow-xs">
            <table className="w-full text-left text-xs">
              <thead className="border-b border-slate-100 bg-slate-50 text-[11px] uppercase tracking-wider text-slate-500">
                <tr>
                  <th className="px-4 py-3">PR_ID</th>
                  <th className="px-4 py-3">Process Type</th>
                  <th className="px-4 py-3">Status</th>
                  <th className="px-4 py-3">Bank Date</th>
                  <th className="px-4 py-3">Reason / Mode</th>
                  <th className="px-4 py-3">Errors</th>
                  <th className="px-4 py-3">Started / Ended</th>
                  <th className="px-4 py-3 text-right">Actions</th>
                </tr>
              </thead>
              <tbody className="divide-y divide-slate-100">
                {(processesQuery.data ?? []).map((p) => (
                  <tr key={p.prId} className="hover:bg-slate-50/70">
                    <td className="px-4 py-3 font-mono font-semibold text-slate-900">{p.prId}</td>
                    <td className="px-4 py-3">
                      <div className="font-medium text-slate-900">{p.prTypeName}</div>
                      <div className="text-[11px] text-slate-400">
                        Type {p.prType} · Branch {p.prBranch || '-'}
                        {p.prContAdhoc ? ` · Acct ${p.prContAdhoc}` : ''}
                      </div>
                    </td>
                    <td className="px-4 py-3">
                      <StatusBadge status={p.prStatus} label={`${p.prStatus} · ${p.prStatusLabel}`} />
                    </td>
                    <td className="px-4 py-3 font-mono text-slate-700">{p.prBankDate || '-'}</td>
                    <td className="px-4 py-3">
                      <div className="font-medium text-slate-700">{p.prReason || '-'}</div>
                      <div className="text-[11px] text-slate-400">
                        {p.prRunType || '-'} · {p.prCreatedBy || '-'}
                      </div>
                    </td>
                    <td className="px-4 py-3 font-mono">
                      {p.prErrors > 0 ? (
                        <span className="rounded bg-rose-50 px-2 py-0.5 font-semibold text-rose-700">
                          {p.prErrors}
                        </span>
                      ) : (
                        <span className="text-slate-400">0</span>
                      )}
                    </td>
                    <td className="px-4 py-3 font-mono text-[11px] text-slate-600">
                      <div>S: {p.prStarted || '-'}</div>
                      <div>E: {p.prEnded || '-'}</div>
                    </td>
                    <td className="px-4 py-3 text-right">
                      <div className="inline-flex items-center gap-1.5">
                        <button
                          onClick={() => setSelectedProcess(p)}
                          className="inline-flex items-center gap-1 rounded-md border border-slate-200 bg-white px-2.5 py-1 text-[11px] font-medium text-slate-700 hover:bg-slate-50"
                        >
                          <FileText className="h-3 w-3" />
                          Logs
                        </button>
                        {canOperate && p.prStatus !== 10 && (
                          <>
                            <button
                              onClick={() =>
                                setConfirmState({
                                  title: `Stop DB Process #${p.prId}`,
                                  description: `Mark BV_PROCESSES #${p.prId} (${p.prTypeName}) as Finished (PR_STATUS=10) via ACTUALIZARI.add_manual_process('stop')?`,
                                  confirmLabel: 'Stop Process',
                                  danger: true,
                                  action: () => runAction(() => api.stopDbProcess(p.prId)),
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
                                  title: `Restart DB Process #${p.prId}`,
                                  description: `Stop BV_PROCESSES #${p.prId} and immediately reset it to PR_STATUS=1?`,
                                  confirmLabel: 'Restart',
                                  action: () => runAction(() => api.restartDbProcess(p.prId)),
                                })
                              }
                              className="inline-flex items-center gap-1 rounded-md border border-indigo-200 bg-indigo-50 px-2.5 py-1 text-[11px] font-medium text-indigo-700 hover:bg-indigo-100"
                            >
                              <RotateCcw className="h-3 w-3" />
                              Restart
                            </button>
                          </>
                        )}
                        {canOperate && p.prStatus === 10 && (
                          <button
                            onClick={() =>
                              setConfirmState({
                                title: `Rerun DB Process #${p.prId}`,
                                description: `Reset BV_PROCESSES #${p.prId} (${p.prTypeName}) to PR_STATUS=1 via ACTUALIZARI.add_manual_process('rerun')?`,
                                confirmLabel: 'Rerun',
                                action: () => runAction(() => api.rerunDbProcess(p.prId)),
                              })
                            }
                            className="inline-flex items-center gap-1 rounded-md border border-indigo-200 bg-indigo-50 px-2.5 py-1 text-[11px] font-medium text-indigo-700 hover:bg-indigo-100"
                          >
                            <RotateCcw className="h-3 w-3" />
                            Rerun
                          </button>
                        )}
                      </div>
                    </td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
        </div>
      )}

      {/* TAB 2: ORACLE DBMS_SCHEDULER */}
      {subTab === 'scheduler' && (
        <div className="overflow-x-auto rounded-xl border border-slate-200 bg-white shadow-xs">
          <table className="w-full text-left text-xs">
            <thead className="border-b border-slate-100 bg-slate-50 text-[11px] uppercase tracking-wider text-slate-500">
              <tr>
                <th className="px-4 py-3">Job Name</th>
                <th className="px-4 py-3">State</th>
                <th className="px-4 py-3">Schedule / Action</th>
                <th className="px-4 py-3">Last Run / Next Run</th>
                <th className="px-4 py-3">Runs / Fails</th>
                <th className="px-4 py-3 text-right">Controls</th>
              </tr>
            </thead>
            <tbody className="divide-y divide-slate-100">
              {(schedulerQuery.data ?? []).map((job: SchedulerJob) => (
                <tr key={job.jobName} className="hover:bg-slate-50/70">
                  <td className="px-4 py-3">
                    <div className="font-mono font-semibold text-slate-900">{job.jobName}</div>
                    <div className="text-[11px] text-slate-500">{job.comments || job.jobType}</div>
                    {job.running && job.runningSessionId && (
                      <div className="mt-0.5 font-mono text-[11px] text-blue-600">
                        SID {job.runningSessionId} · elapsed {job.runningElapsedTime}
                      </div>
                    )}
                  </td>
                  <td className="px-4 py-3">
                    <StatusBadge status={job.running ? 'RUNNING' : job.state || (job.enabled ? 'SCHEDULED' : 'DISABLED')} />
                  </td>
                  <td className="px-4 py-3">
                    <div className="font-mono text-[11px] text-slate-800 max-w-xs truncate" title={job.jobAction || ''}>
                      {job.jobAction || '-'}
                    </div>
                    <div className="font-mono text-[11px] text-slate-400">{job.repeatInterval || 'One-shot'}</div>
                  </td>
                  <td className="px-4 py-3 font-mono text-[11px] text-slate-600">
                    <div>Last: {job.lastStartDate || '-'}</div>
                    <div>Next: {job.nextRunDate || '-'}</div>
                  </td>
                  <td className="px-4 py-3 font-mono">
                    <span className="text-slate-700">{job.runCount}</span>
                    {' / '}
                    <span className={job.failureCount > 0 ? 'font-semibold text-rose-600' : 'text-slate-400'}>
                      {job.failureCount}
                    </span>
                  </td>
                  <td className="px-4 py-3 text-right">
                    <div className="inline-flex flex-wrap justify-end gap-1.5">
                      <button
                        onClick={() => setSelectedSchedHistory(job.jobName)}
                        className="inline-flex items-center gap-1 rounded-md border border-slate-200 bg-white px-2.5 py-1 text-[11px] font-medium text-slate-700 hover:bg-slate-50"
                      >
                        <History className="h-3 w-3" />
                        History
                      </button>
                      {canOperate && !job.running && (
                        <button
                          onClick={() =>
                            setConfirmState({
                              title: `Run ${job.jobName}`,
                              description: `Execute DBMS_SCHEDULER.RUN_JOB('${job.jobName}', use_current_session => FALSE)?`,
                              confirmLabel: 'Run Now',
                              action: () => runAction(() => api.runSchedulerJob(job.jobName)),
                            })
                          }
                          className="inline-flex items-center gap-1 rounded-md border border-emerald-200 bg-emerald-50 px-2.5 py-1 text-[11px] font-medium text-emerald-700 hover:bg-emerald-100"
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
                              description: `Send DBMS_SCHEDULER.STOP_JOB('${job.jobName}') to the running Oracle job?`,
                              confirmLabel: 'Stop Job',
                              danger: true,
                              action: () => runAction(() => api.stopSchedulerJob(job.jobName, false)),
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
                                ? `Stop running Oracle job ${job.jobName} and immediately execute DBMS_SCHEDULER.RUN_JOB?`
                                : `Execute DBMS_SCHEDULER.RUN_JOB('${job.jobName}') right now?`,
                              confirmLabel: 'Restart',
                              action: () => runAction(() => api.restartSchedulerJob(job.jobName, false)),
                            })
                          }
                          className="inline-flex items-center gap-1 rounded-md border border-indigo-200 bg-indigo-50 px-2.5 py-1 text-[11px] font-medium text-indigo-700 hover:bg-indigo-100"
                        >
                          <RotateCcw className="h-3 w-3" />
                          Restart
                        </button>
                      )}
                      {canOperate && (
                        <button
                          onClick={() =>
                            setConfirmState({
                              title: `${job.enabled ? 'Disable' : 'Enable'} ${job.jobName}`,
                              description: `Call DBMS_SCHEDULER.${job.enabled ? 'DISABLE' : 'ENABLE'}('${job.jobName}')?`,
                              confirmLabel: job.enabled ? 'Disable' : 'Enable',
                              danger: job.enabled,
                              action: () => runAction(() => api.toggleSchedulerJob(job.jobName, !job.enabled)),
                            })
                          }
                          className="inline-flex items-center gap-1 rounded-md border border-slate-200 bg-white px-2.5 py-1 text-[11px] font-medium text-slate-700 hover:bg-slate-50"
                        >
                          <Power className="h-3 w-3" />
                          {job.enabled ? 'Disable' : 'Enable'}
                        </button>
                      )}
                    </div>
                  </td>
                </tr>
              ))}
            </tbody>
          </table>
        </div>
      )}

      {/* TAB 3: ONLINE LOGS */}
      {subTab === 'online' && (
        <div className="overflow-x-auto rounded-xl border border-slate-200 bg-white shadow-xs">
          <table className="w-full text-left text-xs">
            <thead className="border-b border-slate-100 bg-slate-50 text-[11px] uppercase tracking-wider text-slate-500">
              <tr>
                <th className="px-4 py-3">Time</th>
                <th className="px-4 py-3">Level</th>
                <th className="px-4 py-3">Program</th>
                <th className="px-4 py-3">Message</th>
              </tr>
            </thead>
            <tbody className="divide-y divide-slate-100">
              {(onlineLogsQuery.data ?? []).map((log) => (
                <tr key={log.lgId}>
                  <td className="px-4 py-2.5 font-mono text-slate-500">{log.lgDateCreated}</td>
                  <td className="px-4 py-2.5">
                    <StatusBadge status={log.lgTypeLabel} />
                  </td>
                  <td className="px-4 py-2.5 font-mono text-slate-800">{log.lgProgram}</td>
                  <td className="px-4 py-2.5 text-slate-700">{log.lgDesc}</td>
                </tr>
              ))}
            </tbody>
          </table>
        </div>
      )}

      {/* Process Logs Slide-over */}
      {selectedProcess && (
        <div className="fixed inset-0 z-40 flex justify-end bg-slate-950/40">
          <div className="flex h-full w-full max-w-2xl flex-col bg-white shadow-2xl">
            <div className="flex items-center justify-between border-b border-slate-200 px-5 py-4">
              <div>
                <h3 className="text-sm font-bold text-slate-900">
                  BV_RUN_LOG · PR_ID #{selectedProcess.prId}
                </h3>
                <p className="text-xs text-slate-500">{selectedProcess.prTypeName}</p>
              </div>
              <button
                onClick={() => setSelectedProcess(null)}
                className="rounded-lg p-1.5 text-slate-400 hover:bg-slate-100 hover:text-slate-700"
              >
                <X className="h-4 w-4" />
              </button>
            </div>
            <div className="flex-1 overflow-y-auto divide-y divide-slate-100 p-4">
              {processLogsQuery.isLoading ? (
                <div className="text-xs text-slate-500">Loading logs...</div>
              ) : (processLogsQuery.data ?? []).length === 0 ? (
                <div className="text-xs text-slate-400">No entries in BV_RUN_LOG for this process.</div>
              ) : (
                (processLogsQuery.data ?? []).map((l) => (
                  <div key={l.lgId} className="py-3 text-xs">
                    <div className="flex items-center justify-between gap-2">
                      <div className="flex items-center gap-2">
                        <StatusBadge status={l.lgTypeLabel} />
                        <span className="font-mono font-semibold text-slate-800">{l.lgProgram}</span>
                      </div>
                      <span className="font-mono text-[11px] text-slate-400">{l.lgDateCreated}</span>
                    </div>
                    <p className="mt-1.5 whitespace-pre-wrap font-mono text-[11px] text-slate-700">{l.lgDesc}</p>
                  </div>
                ))
              )}
            </div>
          </div>
        </div>
      )}

      {/* Scheduler History Slide-over */}
      {selectedSchedHistory && (
        <div className="fixed inset-0 z-40 flex justify-end bg-slate-950/40">
          <div className="flex h-full w-full max-w-2xl flex-col bg-white shadow-2xl">
            <div className="flex items-center justify-between border-b border-slate-200 px-5 py-4">
              <div>
                <h3 className="text-sm font-bold text-slate-900">
                  Run History · {selectedSchedHistory}
                </h3>
                <p className="text-xs text-slate-500">USER_SCHEDULER_JOB_RUN_DETAILS</p>
              </div>
              <button
                onClick={() => setSelectedSchedHistory(null)}
                className="rounded-lg p-1.5 text-slate-400 hover:bg-slate-100 hover:text-slate-700"
              >
                <X className="h-4 w-4" />
              </button>
            </div>
            <div className="flex-1 overflow-y-auto divide-y divide-slate-100 p-4">
              {(schedHistoryQuery.data ?? []).map((h) => (
                <div key={h.logId} className="py-3 text-xs">
                  <div className="flex items-center justify-between">
                    <StatusBadge status={h.status} />
                    <span className="font-mono text-[11px] text-slate-400">{h.actualStartDate || h.logDate}</span>
                  </div>
                  <div className="mt-1 font-mono text-[11px] text-slate-600">
                    Duration: {h.runDuration || '-'} · Error#: {h.errorNum ?? 0}
                  </div>
                  {h.additionalInfo && (
                    <p className="mt-1 whitespace-pre-wrap font-mono text-[11px] text-slate-700">
                      {h.additionalInfo}
                    </p>
                  )}
                </div>
              ))}
            </div>
          </div>
        </div>
      )}

      {/* New Manual Process Modal */}
      {showNewModal && (
        <div className="fixed inset-0 z-50 flex items-center justify-center bg-slate-950/50 p-4">
          <div className="w-full max-w-md rounded-xl border border-slate-200 bg-white shadow-2xl">
            <div className="flex items-center justify-between border-b border-slate-100 px-5 py-4">
              <h3 className="text-sm font-bold text-slate-900">Create Manual DB Process</h3>
              <button onClick={() => setShowNewModal(false)} className="text-slate-400 hover:text-slate-600">
                <X className="h-4 w-4" />
              </button>
            </div>
            <div className="space-y-3 p-5 text-xs">
              <div>
                <label className="mb-1 block font-medium text-slate-700">Process Type (PR_TYPE)</label>
                <select
                  value={newPrType}
                  onChange={(e) => setNewPrType(Number(e.target.value))}
                  className="w-full rounded-lg border border-slate-300 px-3 py-2"
                >
                  {PROCESS_TYPES.map((pt) => (
                    <option key={pt.value} value={pt.value}>
                      {pt.label}
                    </option>
                  ))}
                </select>
              </div>
              <div className="grid grid-cols-2 gap-3">
                <div>
                  <label className="mb-1 block font-medium text-slate-700">Bank Date (dd/MM/yyyy)</label>
                  <input
                    type="text"
                    value={newBankDate}
                    onChange={(e) => setNewBankDate(e.target.value)}
                    placeholder="e.g. 16/12/2026"
                    className="w-full rounded-lg border border-slate-300 px-3 py-2 font-mono"
                  />
                </div>
                <div>
                  <label className="mb-1 block font-medium text-slate-700">Branch</label>
                  <input
                    type="text"
                    value={newBranch}
                    onChange={(e) => setNewBranch(e.target.value)}
                    className="w-full rounded-lg border border-slate-300 px-3 py-2 font-mono"
                  />
                </div>
              </div>
              <div className="grid grid-cols-2 gap-3">
                <div>
                  <label className="mb-1 block font-medium text-slate-700">Reason</label>
                  <input
                    type="text"
                    value={newReason}
                    onChange={(e) => setNewReason(e.target.value)}
                    className="w-full rounded-lg border border-slate-300 px-3 py-2"
                  />
                </div>
                <div>
                  <label className="mb-1 block font-medium text-slate-700">Adhoc Account (optional)</label>
                  <input
                    type="text"
                    value={newContAdhoc}
                    onChange={(e) => setNewContAdhoc(e.target.value)}
                    className="w-full rounded-lg border border-slate-300 px-3 py-2 font-mono"
                  />
                </div>
              </div>
            </div>
            <div className="flex justify-end gap-2 border-t border-slate-100 bg-slate-50 px-5 py-3 rounded-b-xl">
              <button
                onClick={() => setShowNewModal(false)}
                className="rounded-lg border border-slate-300 bg-white px-3.5 py-2 text-xs font-medium text-slate-700"
              >
                Cancel
              </button>
              <button
                onClick={() => createManualMut.mutate()}
                disabled={createManualMut.isPending}
                className="rounded-lg bg-slate-900 px-3.5 py-2 text-xs font-semibold text-white hover:bg-slate-800 disabled:opacity-50"
              >
                {createManualMut.isPending ? 'Creating...' : 'Create Process'}
              </button>
            </div>
          </div>
        </div>
      )}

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
