import { useState } from 'react';
import { useQuery, useQueryClient } from '@tanstack/react-query';
import { Edit2, Lock, Plus, Search, Trash2, X } from 'lucide-react';
import { api } from '../api/client';
import { ConfirmModal } from '../components/ConfirmModal';
import { StatusBadge } from '../components/StatusBadge';
import type {
  ChargeException,
  CoreParameter,
  FeeAccountClass,
  TemplateDetail,
  TrnLimitParam,
} from '../types/bovasig';

interface ParametersPageProps {
  canAdmin: boolean;
}

type ParamTab = 'core' | 'trn-limits' | 'templates' | 'fee-classes' | 'charge-exceptions';

export function ParametersPage({ canAdmin }: ParametersPageProps) {
  const qc = useQueryClient();
  const [tab, setTab] = useState<ParamTab>('core');
  const [search, setSearch] = useState('');
  const [banner, setBanner] = useState<{ ok: boolean; msg: string } | null>(null);

  // Edit modals per tab
  const [editCore, setEditCore] = useState<{ item: CoreParameter; isNew: boolean } | null>(null);
  const [editTrn, setEditTrn] = useState<{ item: TrnLimitParam; isNew: boolean } | null>(null);
  const [editTmpl, setEditTmpl] = useState<{ item: TemplateDetail; isNew: boolean } | null>(null);
  const [editFee, setEditFee] = useState<{ item: FeeAccountClass; isNew: boolean } | null>(null);
  const [editChg, setEditChg] = useState<{ item: ChargeException; isNew: boolean } | null>(null);

  const [confirmDelete, setConfirmDelete] = useState<{
    title: string;
    description: string;
    action: () => Promise<void>;
  } | null>(null);

  const coreQuery = useQuery({
    queryKey: ['params-core', search],
    queryFn: () => api.listCoreParams(search),
    enabled: tab === 'core',
  });
  const trnQuery = useQuery({
    queryKey: ['params-trn', search],
    queryFn: () => api.listTrnLimits(search),
    enabled: tab === 'trn-limits',
  });
  const tmplQuery = useQuery({
    queryKey: ['params-tmpl', search],
    queryFn: () => api.listTemplates(search),
    enabled: tab === 'templates',
  });
  const tmplOptionsQuery = useQuery({
    queryKey: ['params-tmpl-options'],
    queryFn: api.listTemplateOptions,
    enabled: tab === 'templates',
  });
  const feeQuery = useQuery({
    queryKey: ['params-fee', search],
    queryFn: () => api.listFeeClasses(search),
    enabled: tab === 'fee-classes',
  });
  const chgQuery = useQuery({
    queryKey: ['params-chg', search],
    queryFn: () => api.listChargeExceptions(search),
    enabled: tab === 'charge-exceptions',
  });

  const execMutation = async (fn: () => Promise<{ success: boolean; message: string }>, key: string) => {
    try {
      const res = await fn();
      setBanner({ ok: res.success, msg: res.message });
      if (res.success) {
        qc.invalidateQueries({ queryKey: [key] });
      }
      return res.success;
    } catch (err) {
      setBanner({ ok: false, msg: err instanceof Error ? err.message : 'Save failed' });
      return false;
    }
  };

  const openNewModal = () => {
    if (tab === 'core') {
      setEditCore({
        isNew: true,
        item: {
          prParPk: null,
          prId: null,
          prNume: '',
          prValoare1Ro: '',
          prValoare2Ro: '',
          prValoare3Ro: '',
          prValoare1En: '',
          prValoare2En: '',
          prValoare3En: '',
        },
      });
    } else if (tab === 'trn-limits') {
      setEditTrn({
        isNew: true,
        item: {
          id: null,
          accountClass: '',
          stmtTrnnoLimit: 500,
          dayInMonth: 31,
          stmtFreq: 'A',
          description: '',
          status: 1,
        },
      });
    } else if (tab === 'templates') {
      setEditTmpl({
        isNew: true,
        item: {
          tmpldetId: null,
          tmpldetTrnCode: '',
          tmpldetTemplateId: null,
          templateDescription: tmplOptionsQuery.data?.[0] ?? '',
          tmpldetStatus: '1',
        },
      });
    } else if (tab === 'fee-classes') {
      setEditFee({
        isNew: true,
        item: { id: null, accountClass: '', description: '', status: 1 },
      });
    } else if (tab === 'charge-exceptions') {
      setEditChg({
        isNew: true,
        item: { accountClass: '', description: '', acClassType: 'CASA' },
      });
    }
  };

  return (
    <div className="space-y-5">
      <div className="flex flex-wrap items-center justify-between gap-4">
        <div>
          <h1 className="text-xl font-bold text-slate-900">BOVASIG Parameters</h1>
          <p className="text-sm text-slate-500">
            Manage <span className="font-mono">BV_PARAMETRII</span> and all{' '}
            <span className="font-mono">ACTUALIZARI</span>-backed configuration tables.
          </p>
        </div>
        {canAdmin ? (
          <button
            onClick={openNewModal}
            className="inline-flex items-center gap-1.5 rounded-lg bg-slate-900 px-3.5 py-2 text-xs font-semibold text-white hover:bg-slate-800"
          >
            <Plus className="h-4 w-4" />
            Add Entry
          </button>
        ) : (
          <div className="inline-flex items-center gap-1.5 rounded-lg border border-amber-200 bg-amber-50 px-3 py-1.5 text-xs text-amber-800">
            <Lock className="h-3.5 w-3.5" />
            Read-only (ADMIN role required to edit)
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

      {/* Tabs */}
      <div className="flex flex-wrap gap-1 border-b border-slate-200">
        {[
          { id: 'core', label: 'BV_PARAMETRII' },
          { id: 'trn-limits', label: 'BV_TRN_LIMIT_PARAMS' },
          { id: 'templates', label: 'BV_TEMPLATE_DETAILS' },
          { id: 'fee-classes', label: 'BV_FEES_ACCOUNT_CLASSES' },
          { id: 'charge-exceptions', label: 'BV_CHARGE_EXCEPTIONS' },
        ].map((t) => (
          <button
            key={t.id}
            onClick={() => {
              setTab(t.id as ParamTab);
              setSearch('');
            }}
            className={`border-b-2 px-3.5 py-2.5 font-mono text-xs font-semibold transition ${
              tab === t.id
                ? 'border-indigo-600 text-indigo-700'
                : 'border-transparent text-slate-500 hover:text-slate-800'
            }`}
          >
            {t.label}
          </button>
        ))}
      </div>

      {/* Search */}
      <div className="relative max-w-md">
        <Search className="pointer-events-none absolute left-3 top-2.5 h-4 w-4 text-slate-400" />
        <input
          type="text"
          value={search}
          onChange={(e) => setSearch(e.target.value)}
          placeholder="Filter parameters..."
          className="w-full rounded-lg border border-slate-200 bg-white py-2 pl-9 pr-3 text-xs focus:border-indigo-500 focus:outline-none"
        />
      </div>

      {/* 1. BV_PARAMETRII */}
      {tab === 'core' && (
        <div className="overflow-x-auto rounded-xl border border-slate-200 bg-white shadow-xs">
          <table className="w-full text-left text-xs">
            <thead className="border-b border-slate-100 bg-slate-50 text-[11px] uppercase tracking-wider text-slate-500">
              <tr>
                <th className="px-4 py-3">PR_NUME</th>
                <th className="px-4 py-3">Valoare 1 (EN)</th>
                <th className="px-4 py-3">Valoare 2 (EN)</th>
                <th className="px-4 py-3">Valoare 3 (EN)</th>
                <th className="px-4 py-3">Updated</th>
                {canAdmin && <th className="px-4 py-3 text-right">Actions</th>}
              </tr>
            </thead>
            <tbody className="divide-y divide-slate-100">
              {(coreQuery.data ?? []).map((p) => (
                <tr key={p.prParPk ?? p.prNume} className="hover:bg-slate-50/70">
                  <td className="px-4 py-3 font-mono font-semibold text-slate-900">{p.prNume}</td>
                  <td className="px-4 py-3 font-mono text-slate-700 max-w-xs truncate" title={p.prValoare1En || ''}>
                    {p.prValoare1En || '-'}
                  </td>
                  <td className="px-4 py-3 font-mono text-slate-600 max-w-xs truncate" title={p.prValoare2En || ''}>
                    {p.prValoare2En || '-'}
                  </td>
                  <td className="px-4 py-3 font-mono text-slate-600 max-w-xs truncate" title={p.prValoare3En || ''}>
                    {p.prValoare3En || '-'}
                  </td>
                  <td className="px-4 py-3 text-[11px] text-slate-400">
                    {p.prVerificatDe || p.prCreatDe || '-'} · {p.prVerificatLa || p.prCreatLa || '-'}
                  </td>
                  {canAdmin && (
                    <td className="px-4 py-3 text-right">
                      <div className="inline-flex gap-1.5">
                        <button
                          onClick={() => setEditCore({ isNew: false, item: { ...p } })}
                          className="rounded-md border border-slate-200 p-1.5 text-slate-600 hover:bg-slate-50"
                          title="Edit"
                        >
                          <Edit2 className="h-3.5 w-3.5" />
                        </button>
                        <button
                          onClick={() =>
                            setConfirmDelete({
                              title: `Delete ${p.prNume}`,
                              description: `Delete parameter "${p.prNume}" (PK ${p.prParPk}) via ACTUALIZARI.update_parametru_g?`,
                              action: async () => {
                                await execMutation(
                                  () => api.deleteCoreParam(p.prParPk!, p.prNume),
                                  'params-core'
                                );
                                setConfirmDelete(null);
                              },
                            })
                          }
                          className="rounded-md border border-rose-200 p-1.5 text-rose-600 hover:bg-rose-50"
                          title="Delete"
                        >
                          <Trash2 className="h-3.5 w-3.5" />
                        </button>
                      </div>
                    </td>
                  )}
                </tr>
              ))}
            </tbody>
          </table>
        </div>
      )}

      {/* 2. BV_TRN_LIMIT_PARAMS */}
      {tab === 'trn-limits' && (
        <div className="overflow-x-auto rounded-xl border border-slate-200 bg-white shadow-xs">
          <table className="w-full text-left text-xs">
            <thead className="border-b border-slate-100 bg-slate-50 text-[11px] uppercase tracking-wider text-slate-500">
              <tr>
                <th className="px-4 py-3">Account Class</th>
                <th className="px-4 py-3">TRN Limit</th>
                <th className="px-4 py-3">Freq / Day</th>
                <th className="px-4 py-3">Description</th>
                <th className="px-4 py-3">Status</th>
                {canAdmin && <th className="px-4 py-3 text-right">Actions</th>}
              </tr>
            </thead>
            <tbody className="divide-y divide-slate-100">
              {(trnQuery.data ?? []).map((t) => (
                <tr key={t.id} className="hover:bg-slate-50/70">
                  <td className="px-4 py-3 font-mono font-semibold text-slate-900">{t.accountClass}</td>
                  <td className="px-4 py-3 font-mono text-slate-800">{t.stmtTrnnoLimit ?? '-'}</td>
                  <td className="px-4 py-3 font-mono text-slate-600">
                    {t.stmtFreq || '-'} / day {t.dayInMonth ?? '-'}
                  </td>
                  <td className="px-4 py-3 text-slate-700">{t.description || '-'}</td>
                  <td className="px-4 py-3">
                    <StatusBadge status={t.status === 1 ? 'ACTIVE' : 'INACTIVE'} />
                  </td>
                  {canAdmin && (
                    <td className="px-4 py-3 text-right">
                      <div className="inline-flex gap-1.5">
                        <button
                          onClick={() => setEditTrn({ isNew: false, item: { ...t } })}
                          className="rounded-md border border-slate-200 p-1.5 text-slate-600 hover:bg-slate-50"
                        >
                          <Edit2 className="h-3.5 w-3.5" />
                        </button>
                        {t.status === 1 && (
                          <button
                            onClick={() =>
                              setConfirmDelete({
                                title: `Deactivate ${t.accountClass}`,
                                description: `Mark transaction limit rule #${t.id} (${t.accountClass}) inactive?`,
                                action: async () => {
                                  await execMutation(() => api.deactivateTrnLimit(t.id!), 'params-trn');
                                  setConfirmDelete(null);
                                },
                              })
                            }
                            className="rounded-md border border-rose-200 p-1.5 text-rose-600 hover:bg-rose-50"
                          >
                            <Trash2 className="h-3.5 w-3.5" />
                          </button>
                        )}
                      </div>
                    </td>
                  )}
                </tr>
              ))}
            </tbody>
          </table>
        </div>
      )}

      {/* 3. BV_TEMPLATE_DETAILS */}
      {tab === 'templates' && (
        <div className="overflow-x-auto rounded-xl border border-slate-200 bg-white shadow-xs">
          <table className="w-full text-left text-xs">
            <thead className="border-b border-slate-100 bg-slate-50 text-[11px] uppercase tracking-wider text-slate-500">
              <tr>
                <th className="px-4 py-3">TRN Code</th>
                <th className="px-4 py-3">Template Description</th>
                <th className="px-4 py-3">Module / DB-CR / Transfer</th>
                <th className="px-4 py-3">Status</th>
                {canAdmin && <th className="px-4 py-3 text-right">Actions</th>}
              </tr>
            </thead>
            <tbody className="divide-y divide-slate-100">
              {(tmplQuery.data ?? []).map((t) => (
                <tr key={t.tmpldetId} className="hover:bg-slate-50/70">
                  <td className="px-4 py-3 font-mono font-semibold text-slate-900">{t.tmpldetTrnCode}</td>
                  <td className="px-4 py-3 text-slate-800">{t.templateDescription}</td>
                  <td className="px-4 py-3 font-mono text-[11px] text-slate-500">
                    {t.likeModule || '%'} · {t.tmplDbCr || '%'} · {t.transferType || '%'}
                  </td>
                  <td className="px-4 py-3">
                    <StatusBadge status={t.tmpldetStatus === '1' ? 'ACTIVE' : 'INACTIVE'} />
                  </td>
                  {canAdmin && (
                    <td className="px-4 py-3 text-right">
                      <div className="inline-flex gap-1.5">
                        <button
                          onClick={() => setEditTmpl({ isNew: false, item: { ...t } })}
                          className="rounded-md border border-slate-200 p-1.5 text-slate-600 hover:bg-slate-50"
                        >
                          <Edit2 className="h-3.5 w-3.5" />
                        </button>
                        {t.tmpldetStatus === '1' && (
                          <button
                            onClick={() =>
                              setConfirmDelete({
                                title: `Deactivate ${t.tmpldetTrnCode}`,
                                description: `Deactivate template mapping for TRN code ${t.tmpldetTrnCode}?`,
                                action: async () => {
                                  await execMutation(
                                    () =>
                                      api.deactivateTemplate(
                                        t.tmpldetId!,
                                        t.tmpldetTrnCode,
                                        t.templateDescription
                                      ),
                                    'params-tmpl'
                                  );
                                  setConfirmDelete(null);
                                },
                              })
                            }
                            className="rounded-md border border-rose-200 p-1.5 text-rose-600 hover:bg-rose-50"
                          >
                            <Trash2 className="h-3.5 w-3.5" />
                          </button>
                        )}
                      </div>
                    </td>
                  )}
                </tr>
              ))}
            </tbody>
          </table>
        </div>
      )}

      {/* 4. BV_FEES_ACCOUNT_CLASSES */}
      {tab === 'fee-classes' && (
        <div className="overflow-x-auto rounded-xl border border-slate-200 bg-white shadow-xs">
          <table className="w-full text-left text-xs">
            <thead className="border-b border-slate-100 bg-slate-50 text-[11px] uppercase tracking-wider text-slate-500">
              <tr>
                <th className="px-4 py-3">Account Class</th>
                <th className="px-4 py-3">Description</th>
                <th className="px-4 py-3">Start / End</th>
                <th className="px-4 py-3">Status</th>
                {canAdmin && <th className="px-4 py-3 text-right">Actions</th>}
              </tr>
            </thead>
            <tbody className="divide-y divide-slate-100">
              {(feeQuery.data ?? []).map((f) => (
                <tr key={f.id} className="hover:bg-slate-50/70">
                  <td className="px-4 py-3 font-mono font-semibold text-slate-900">{f.accountClass}</td>
                  <td className="px-4 py-3 text-slate-800">{f.description}</td>
                  <td className="px-4 py-3 font-mono text-[11px] text-slate-500">
                    {f.startDate || '-'} → {f.endDate || 'open'}
                  </td>
                  <td className="px-4 py-3">
                    <StatusBadge status={f.status === 1 ? 'ACTIVE' : 'INACTIVE'} />
                  </td>
                  {canAdmin && (
                    <td className="px-4 py-3 text-right">
                      <div className="inline-flex gap-1.5">
                        <button
                          onClick={() => setEditFee({ isNew: false, item: { ...f } })}
                          className="rounded-md border border-slate-200 p-1.5 text-slate-600 hover:bg-slate-50"
                        >
                          <Edit2 className="h-3.5 w-3.5" />
                        </button>
                        {f.status === 1 && (
                          <button
                            onClick={() =>
                              setConfirmDelete({
                                title: `Deactivate ${f.accountClass}`,
                                description: `Deactivate SOF account class ${f.accountClass}?`,
                                action: async () => {
                                  await execMutation(
                                    () => api.deactivateFeeClass(f.id!, f.accountClass, f.description),
                                    'params-fee'
                                  );
                                  setConfirmDelete(null);
                                },
                              })
                            }
                            className="rounded-md border border-rose-200 p-1.5 text-rose-600 hover:bg-rose-50"
                          >
                            <Trash2 className="h-3.5 w-3.5" />
                          </button>
                        )}
                      </div>
                    </td>
                  )}
                </tr>
              ))}
            </tbody>
          </table>
        </div>
      )}

      {/* 5. BV_CHARGE_EXCEPTIONS */}
      {tab === 'charge-exceptions' && (
        <div className="overflow-x-auto rounded-xl border border-slate-200 bg-white shadow-xs">
          <table className="w-full text-left text-xs">
            <thead className="border-b border-slate-100 bg-slate-50 text-[11px] uppercase tracking-wider text-slate-500">
              <tr>
                <th className="px-4 py-3">Account Class</th>
                <th className="px-4 py-3">Type</th>
                <th className="px-4 py-3">Description</th>
                <th className="px-4 py-3">Created</th>
                {canAdmin && <th className="px-4 py-3 text-right">Actions</th>}
              </tr>
            </thead>
            <tbody className="divide-y divide-slate-100">
              {(chgQuery.data ?? []).map((c) => (
                <tr key={c.accountClass} className="hover:bg-slate-50/70">
                  <td className="px-4 py-3 font-mono font-semibold text-slate-900">{c.accountClass}</td>
                  <td className="px-4 py-3 font-mono text-slate-700">{c.acClassType}</td>
                  <td className="px-4 py-3 text-slate-800">{c.description}</td>
                  <td className="px-4 py-3 text-[11px] text-slate-400">
                    {c.createdBy || '-'} · {c.dateCreated || '-'}
                  </td>
                  {canAdmin && (
                    <td className="px-4 py-3 text-right">
                      <div className="inline-flex gap-1.5">
                        <button
                          onClick={() => setEditChg({ isNew: false, item: { ...c } })}
                          className="rounded-md border border-slate-200 p-1.5 text-slate-600 hover:bg-slate-50"
                        >
                          <Edit2 className="h-3.5 w-3.5" />
                        </button>
                        <button
                          onClick={() =>
                            setConfirmDelete({
                              title: `Delete Exception ${c.accountClass}`,
                              description: `Remove ${c.accountClass} from BV_CHARGE_EXCEPTIONS?`,
                              action: async () => {
                                await execMutation(
                                  () => api.deleteChargeException(c.accountClass, c.description, c.acClassType),
                                  'params-chg'
                                );
                                setConfirmDelete(null);
                              },
                            })
                          }
                          className="rounded-md border border-rose-200 p-1.5 text-rose-600 hover:bg-rose-50"
                        >
                          <Trash2 className="h-3.5 w-3.5" />
                        </button>
                      </div>
                    </td>
                  )}
                </tr>
              ))}
            </tbody>
          </table>
        </div>
      )}

      {/* Core Parameter Edit Modal */}
      {editCore && (
        <div className="fixed inset-0 z-50 flex items-center justify-center bg-slate-950/50 p-4">
          <div className="w-full max-w-xl rounded-xl border border-slate-200 bg-white shadow-2xl">
            <div className="flex items-center justify-between border-b border-slate-100 px-5 py-4">
              <h3 className="text-sm font-bold text-slate-900">
                {editCore.isNew ? 'Add BV_PARAMETRII Entry' : `Edit ${editCore.item.prNume}`}
              </h3>
              <button onClick={() => setEditCore(null)} className="text-slate-400 hover:text-slate-600">
                <X className="h-4 w-4" />
              </button>
            </div>
            <div className="space-y-3 p-5 text-xs">
              <div>
                <label className="mb-1 block font-medium text-slate-700">Parameter Name (PR_NUME)</label>
                <input
                  type="text"
                  value={editCore.item.prNume}
                  onChange={(e) => setEditCore({ ...editCore, item: { ...editCore.item, prNume: e.target.value } })}
                  className="w-full rounded-lg border border-slate-300 px-3 py-2 font-mono"
                />
              </div>
              <div className="grid grid-cols-2 gap-3">
                <div>
                  <label className="mb-1 block font-medium text-slate-700">Valoare 1 (EN)</label>
                  <input
                    type="text"
                    value={editCore.item.prValoare1En ?? ''}
                    onChange={(e) =>
                      setEditCore({ ...editCore, item: { ...editCore.item, prValoare1En: e.target.value } })
                    }
                    className="w-full rounded-lg border border-slate-300 px-3 py-2 font-mono"
                  />
                </div>
                <div>
                  <label className="mb-1 block font-medium text-slate-700">Valoare 1 (RO)</label>
                  <input
                    type="text"
                    value={editCore.item.prValoare1Ro ?? ''}
                    onChange={(e) =>
                      setEditCore({ ...editCore, item: { ...editCore.item, prValoare1Ro: e.target.value } })
                    }
                    className="w-full rounded-lg border border-slate-300 px-3 py-2 font-mono"
                  />
                </div>
                <div>
                  <label className="mb-1 block font-medium text-slate-700">Valoare 2 (EN)</label>
                  <input
                    type="text"
                    value={editCore.item.prValoare2En ?? ''}
                    onChange={(e) =>
                      setEditCore({ ...editCore, item: { ...editCore.item, prValoare2En: e.target.value } })
                    }
                    className="w-full rounded-lg border border-slate-300 px-3 py-2 font-mono"
                  />
                </div>
                <div>
                  <label className="mb-1 block font-medium text-slate-700">Valoare 2 (RO)</label>
                  <input
                    type="text"
                    value={editCore.item.prValoare2Ro ?? ''}
                    onChange={(e) =>
                      setEditCore({ ...editCore, item: { ...editCore.item, prValoare2Ro: e.target.value } })
                    }
                    className="w-full rounded-lg border border-slate-300 px-3 py-2 font-mono"
                  />
                </div>
                <div>
                  <label className="mb-1 block font-medium text-slate-700">Valoare 3 (EN)</label>
                  <input
                    type="text"
                    value={editCore.item.prValoare3En ?? ''}
                    onChange={(e) =>
                      setEditCore({ ...editCore, item: { ...editCore.item, prValoare3En: e.target.value } })
                    }
                    className="w-full rounded-lg border border-slate-300 px-3 py-2 font-mono"
                  />
                </div>
                <div>
                  <label className="mb-1 block font-medium text-slate-700">Valoare 3 (RO)</label>
                  <input
                    type="text"
                    value={editCore.item.prValoare3Ro ?? ''}
                    onChange={(e) =>
                      setEditCore({ ...editCore, item: { ...editCore.item, prValoare3Ro: e.target.value } })
                    }
                    className="w-full rounded-lg border border-slate-300 px-3 py-2 font-mono"
                  />
                </div>
              </div>
            </div>
            <div className="flex justify-end gap-2 border-t border-slate-100 bg-slate-50 px-5 py-3 rounded-b-xl">
              <button
                onClick={() => setEditCore(null)}
                className="rounded-lg border border-slate-300 bg-white px-3.5 py-2 text-xs font-medium text-slate-700"
              >
                Cancel
              </button>
              <button
                onClick={async () => {
                  const ok = await execMutation(
                    () =>
                      editCore.isNew
                        ? api.createCoreParam(editCore.item)
                        : api.updateCoreParam(editCore.item.prParPk!, editCore.item),
                    'params-core'
                  );
                  if (ok) setEditCore(null);
                }}
                className="rounded-lg bg-slate-900 px-4 py-2 text-xs font-semibold text-white hover:bg-slate-800"
              >
                Save Parameter
              </button>
            </div>
          </div>
        </div>
      )}

      {/* TRN Limit Edit Modal */}
      {editTrn && (
        <div className="fixed inset-0 z-50 flex items-center justify-center bg-slate-950/50 p-4">
          <div className="w-full max-w-md rounded-xl border border-slate-200 bg-white shadow-2xl">
            <div className="flex items-center justify-between border-b border-slate-100 px-5 py-4">
              <h3 className="text-sm font-bold text-slate-900">
                {editTrn.isNew ? 'Add Transaction Limit' : `Edit ${editTrn.item.accountClass}`}
              </h3>
              <button onClick={() => setEditTrn(null)} className="text-slate-400 hover:text-slate-600">
                <X className="h-4 w-4" />
              </button>
            </div>
            <div className="space-y-3 p-5 text-xs">
              <div className="grid grid-cols-2 gap-3">
                <div>
                  <label className="mb-1 block font-medium text-slate-700">Account Class</label>
                  <input
                    type="text"
                    maxLength={6}
                    value={editTrn.item.accountClass}
                    onChange={(e) =>
                      setEditTrn({ ...editTrn, item: { ...editTrn.item, accountClass: e.target.value } })
                    }
                    className="w-full rounded-lg border border-slate-300 px-3 py-2 font-mono"
                  />
                </div>
                <div>
                  <label className="mb-1 block font-medium text-slate-700">TRN Limit</label>
                  <input
                    type="number"
                    value={editTrn.item.stmtTrnnoLimit ?? ''}
                    onChange={(e) =>
                      setEditTrn({
                        ...editTrn,
                        item: { ...editTrn.item, stmtTrnnoLimit: Number(e.target.value) },
                      })
                    }
                    className="w-full rounded-lg border border-slate-300 px-3 py-2 font-mono"
                  />
                </div>
                <div>
                  <label className="mb-1 block font-medium text-slate-700">Frequency (A/M)</label>
                  <input
                    type="text"
                    maxLength={1}
                    value={editTrn.item.stmtFreq ?? ''}
                    onChange={(e) => setEditTrn({ ...editTrn, item: { ...editTrn.item, stmtFreq: e.target.value } })}
                    className="w-full rounded-lg border border-slate-300 px-3 py-2 font-mono"
                  />
                </div>
                <div>
                  <label className="mb-1 block font-medium text-slate-700">Day in Month</label>
                  <input
                    type="number"
                    value={editTrn.item.dayInMonth ?? ''}
                    onChange={(e) =>
                      setEditTrn({ ...editTrn, item: { ...editTrn.item, dayInMonth: Number(e.target.value) } })
                    }
                    className="w-full rounded-lg border border-slate-300 px-3 py-2 font-mono"
                  />
                </div>
              </div>
              <div>
                <label className="mb-1 block font-medium text-slate-700">Description</label>
                <input
                  type="text"
                  value={editTrn.item.description ?? ''}
                  onChange={(e) =>
                    setEditTrn({ ...editTrn, item: { ...editTrn.item, description: e.target.value } })
                  }
                  className="w-full rounded-lg border border-slate-300 px-3 py-2"
                />
              </div>
            </div>
            <div className="flex justify-end gap-2 border-t border-slate-100 bg-slate-50 px-5 py-3 rounded-b-xl">
              <button
                onClick={() => setEditTrn(null)}
                className="rounded-lg border border-slate-300 bg-white px-3.5 py-2 text-xs font-medium text-slate-700"
              >
                Cancel
              </button>
              <button
                onClick={async () => {
                  const ok = await execMutation(
                    () =>
                      editTrn.isNew
                        ? api.createTrnLimit(editTrn.item)
                        : api.updateTrnLimit(editTrn.item.id!, editTrn.item),
                    'params-trn'
                  );
                  if (ok) setEditTrn(null);
                }}
                className="rounded-lg bg-slate-900 px-4 py-2 text-xs font-semibold text-white hover:bg-slate-800"
              >
                Save Rule
              </button>
            </div>
          </div>
        </div>
      )}

      {/* Template Detail Edit Modal */}
      {editTmpl && (
        <div className="fixed inset-0 z-50 flex items-center justify-center bg-slate-950/50 p-4">
          <div className="w-full max-w-md rounded-xl border border-slate-200 bg-white shadow-2xl">
            <div className="flex items-center justify-between border-b border-slate-100 px-5 py-4">
              <h3 className="text-sm font-bold text-slate-900">
                {editTmpl.isNew ? 'Add Template Mapping' : `Edit TRN ${editTmpl.item.tmpldetTrnCode}`}
              </h3>
              <button onClick={() => setEditTmpl(null)} className="text-slate-400 hover:text-slate-600">
                <X className="h-4 w-4" />
              </button>
            </div>
            <div className="space-y-3 p-5 text-xs">
              <div>
                <label className="mb-1 block font-medium text-slate-700">TRN Code (3 chars)</label>
                <input
                  type="text"
                  maxLength={3}
                  value={editTmpl.item.tmpldetTrnCode}
                  onChange={(e) =>
                    setEditTmpl({ ...editTmpl, item: { ...editTmpl.item, tmpldetTrnCode: e.target.value } })
                  }
                  className="w-full rounded-lg border border-slate-300 px-3 py-2 font-mono"
                />
              </div>
              <div>
                <label className="mb-1 block font-medium text-slate-700">Template (BV_TEMPLATES)</label>
                <select
                  value={editTmpl.item.templateDescription}
                  onChange={(e) =>
                    setEditTmpl({ ...editTmpl, item: { ...editTmpl.item, templateDescription: e.target.value } })
                  }
                  className="w-full rounded-lg border border-slate-300 px-3 py-2"
                >
                  {(tmplOptionsQuery.data ?? []).map((opt) => (
                    <option key={opt} value={opt}>
                      {opt}
                    </option>
                  ))}
                </select>
              </div>
            </div>
            <div className="flex justify-end gap-2 border-t border-slate-100 bg-slate-50 px-5 py-3 rounded-b-xl">
              <button
                onClick={() => setEditTmpl(null)}
                className="rounded-lg border border-slate-300 bg-white px-3.5 py-2 text-xs font-medium text-slate-700"
              >
                Cancel
              </button>
              <button
                onClick={async () => {
                  const ok = await execMutation(
                    () =>
                      editTmpl.isNew
                        ? api.createTemplate(editTmpl.item)
                        : api.updateTemplate(editTmpl.item.tmpldetId!, editTmpl.item),
                    'params-tmpl'
                  );
                  if (ok) setEditTmpl(null);
                }}
                className="rounded-lg bg-slate-900 px-4 py-2 text-xs font-semibold text-white hover:bg-slate-800"
              >
                Save Mapping
              </button>
            </div>
          </div>
        </div>
      )}

      {/* Fee Account Class Edit Modal */}
      {editFee && (
        <div className="fixed inset-0 z-50 flex items-center justify-center bg-slate-950/50 p-4">
          <div className="w-full max-w-md rounded-xl border border-slate-200 bg-white shadow-2xl">
            <div className="flex items-center justify-between border-b border-slate-100 px-5 py-4">
              <h3 className="text-sm font-bold text-slate-900">
                {editFee.isNew ? 'Add Fee Account Class' : `Edit ${editFee.item.accountClass}`}
              </h3>
              <button onClick={() => setEditFee(null)} className="text-slate-400 hover:text-slate-600">
                <X className="h-4 w-4" />
              </button>
            </div>
            <div className="space-y-3 p-5 text-xs">
              <div>
                <label className="mb-1 block font-medium text-slate-700">Account Class</label>
                <input
                  type="text"
                  maxLength={6}
                  value={editFee.item.accountClass}
                  onChange={(e) =>
                    setEditFee({ ...editFee, item: { ...editFee.item, accountClass: e.target.value } })
                  }
                  className="w-full rounded-lg border border-slate-300 px-3 py-2 font-mono"
                />
              </div>
              <div>
                <label className="mb-1 block font-medium text-slate-700">Description</label>
                <input
                  type="text"
                  value={editFee.item.description}
                  onChange={(e) =>
                    setEditFee({ ...editFee, item: { ...editFee.item, description: e.target.value } })
                  }
                  className="w-full rounded-lg border border-slate-300 px-3 py-2"
                />
              </div>
            </div>
            <div className="flex justify-end gap-2 border-t border-slate-100 bg-slate-50 px-5 py-3 rounded-b-xl">
              <button
                onClick={() => setEditFee(null)}
                className="rounded-lg border border-slate-300 bg-white px-3.5 py-2 text-xs font-medium text-slate-700"
              >
                Cancel
              </button>
              <button
                onClick={async () => {
                  const ok = await execMutation(
                    () =>
                      editFee.isNew
                        ? api.createFeeClass(editFee.item)
                        : api.updateFeeClass(editFee.item.id!, editFee.item),
                    'params-fee'
                  );
                  if (ok) setEditFee(null);
                }}
                className="rounded-lg bg-slate-900 px-4 py-2 text-xs font-semibold text-white hover:bg-slate-800"
              >
                Save Class
              </button>
            </div>
          </div>
        </div>
      )}

      {/* Charge Exception Edit Modal */}
      {editChg && (
        <div className="fixed inset-0 z-50 flex items-center justify-center bg-slate-950/50 p-4">
          <div className="w-full max-w-md rounded-xl border border-slate-200 bg-white shadow-2xl">
            <div className="flex items-center justify-between border-b border-slate-100 px-5 py-4">
              <h3 className="text-sm font-bold text-slate-900">
                {editChg.isNew ? 'Add Charge Exception' : `Edit ${editChg.item.accountClass}`}
              </h3>
              <button onClick={() => setEditChg(null)} className="text-slate-400 hover:text-slate-600">
                <X className="h-4 w-4" />
              </button>
            </div>
            <div className="space-y-3 p-5 text-xs">
              <div className="grid grid-cols-2 gap-3">
                <div>
                  <label className="mb-1 block font-medium text-slate-700">Account Class</label>
                  <input
                    type="text"
                    disabled={!editChg.isNew}
                    value={editChg.item.accountClass}
                    onChange={(e) =>
                      setEditChg({ ...editChg, item: { ...editChg.item, accountClass: e.target.value } })
                    }
                    className="w-full rounded-lg border border-slate-300 px-3 py-2 font-mono disabled:bg-slate-100"
                  />
                </div>
                <div>
                  <label className="mb-1 block font-medium text-slate-700">Class Type</label>
                  <select
                    value={editChg.item.acClassType}
                    onChange={(e) =>
                      setEditChg({ ...editChg, item: { ...editChg.item, acClassType: e.target.value } })
                    }
                    className="w-full rounded-lg border border-slate-300 px-3 py-2 font-mono"
                  >
                    <option value="CASA">CASA</option>
                    <option value="LOAN">LOAN</option>
                    <option value="TD">TD</option>
                  </select>
                </div>
              </div>
              <div>
                <label className="mb-1 block font-medium text-slate-700">Description</label>
                <input
                  type="text"
                  value={editChg.item.description}
                  onChange={(e) =>
                    setEditChg({ ...editChg, item: { ...editChg.item, description: e.target.value } })
                  }
                  className="w-full rounded-lg border border-slate-300 px-3 py-2"
                />
              </div>
            </div>
            <div className="flex justify-end gap-2 border-t border-slate-100 bg-slate-50 px-5 py-3 rounded-b-xl">
              <button
                onClick={() => setEditChg(null)}
                className="rounded-lg border border-slate-300 bg-white px-3.5 py-2 text-xs font-medium text-slate-700"
              >
                Cancel
              </button>
              <button
                onClick={async () => {
                  const ok = await execMutation(
                    () =>
                      editChg.isNew
                        ? api.createChargeException(editChg.item)
                        : api.updateChargeException(editChg.item.accountClass, editChg.item),
                    'params-chg'
                  );
                  if (ok) setEditChg(null);
                }}
                className="rounded-lg bg-slate-900 px-4 py-2 text-xs font-semibold text-white hover:bg-slate-800"
              >
                Save Exception
              </button>
            </div>
          </div>
        </div>
      )}

      <ConfirmModal
        open={confirmDelete !== null}
        title={confirmDelete?.title ?? ''}
        description={confirmDelete?.description ?? ''}
        confirmLabel="Confirm"
        danger
        onConfirm={() => confirmDelete?.action()}
        onClose={() => setConfirmDelete(null)}
      />
    </div>
  );
}
