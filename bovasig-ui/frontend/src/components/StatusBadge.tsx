interface StatusBadgeProps {
  status: string | number;
  label?: string;
}

export function StatusBadge({ status, label }: StatusBadgeProps) {
  const s = String(status).toUpperCase();
  let cls = 'bg-slate-100 text-slate-700 border-slate-200';
  let dot = 'bg-slate-400';

  if (s === 'RUNNING' || s === '2' || s === '4' || s === 'BLOCKED') {
    cls = 'bg-blue-50 text-blue-700 border-blue-200';
    dot = 'bg-blue-500 animate-pulse';
  } else if (s === 'COMPLETED' || s === 'SUCCEEDED' || s === '10' || s === 'ACTIVE' || s === 'ENABLED' || s === 'NORMAL') {
    cls = 'bg-emerald-50 text-emerald-700 border-emerald-200';
    dot = 'bg-emerald-500';
  } else if (s === 'READY' || s === '3' || s === '1' || s === 'SCHEDULED' || s === 'INITIATED' || s === 'SKIPPED' || s === 'STANDBY') {
    cls = 'bg-amber-50 text-amber-800 border-amber-200';
    dot = 'bg-amber-500';
  } else if (s === 'FAILED' || s === 'ERROR' || s === 'BROKEN') {
    cls = 'bg-rose-50 text-rose-700 border-rose-200';
    dot = 'bg-rose-500';
  } else if (s === 'STOPPED' || s === 'DISABLED' || s === 'PAUSED' || s === '0' || s === 'INACTIVE' || s === 'IDLE') {
    cls = 'bg-slate-100 text-slate-600 border-slate-300';
    dot = 'bg-slate-400';
  }

  return (
    <span className={`inline-flex items-center gap-1.5 rounded-full border px-2.5 py-0.5 text-xs font-medium ${cls}`}>
      <span className={`h-1.5 w-1.5 rounded-full ${dot}`} />
      {label ?? String(status)}
    </span>
  );
}
