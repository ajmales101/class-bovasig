import type { ReactNode } from 'react';
import {
  Activity,
  CalendarClock,
  Database,
  Layers,
  LogOut,
  Pause,
  Play,
  RefreshCw,
  Server,
  ShieldCheck,
  SlidersHorizontal,
} from 'lucide-react';
import type { AuthUser } from '../types/bovasig';

export type NavTab = 'dashboard' | 'file-progress' | 'scheduled-jobs' | 'db-jobs' | 'java-jobs' | 'parameters';

interface LayoutProps {
  user: AuthUser;
  activeTab: NavTab;
  onSelectTab: (tab: NavTab) => void;
  autoRefresh: boolean;
  onToggleAutoRefresh: () => void;
  onManualRefresh: () => void;
  onLogout: () => void;
  bankingDate?: string;
  children: ReactNode;
}

const navItems: { id: NavTab; label: string; icon: typeof Activity; subtitle: string }[] = [
  { id: 'dashboard', label: 'Overview', icon: Activity, subtitle: 'EOD & live health' },
  { id: 'file-progress', label: 'Files & Concat', icon: Layers, subtitle: 'Live generation & merging' },
  { id: 'scheduled-jobs', label: 'Scheduled (Quartz)', icon: CalendarClock, subtitle: 'Replaces Linux crontab' },
  { id: 'db-jobs', label: 'DB Jobs & Status', icon: Database, subtitle: 'BV_PROCESSES & Scheduler' },
  { id: 'java-jobs', label: 'Java Jobs', icon: Server, subtitle: 'Run, stream & stop JVMs' },
  { id: 'parameters', label: 'Parameters', icon: SlidersHorizontal, subtitle: 'ACTUALIZARI config' },
];

export function Layout({
  user,
  activeTab,
  onSelectTab,
  autoRefresh,
  onToggleAutoRefresh,
  onManualRefresh,
  onLogout,
  bankingDate,
  children,
}: LayoutProps) {
  const isMock = user.activeProfile.toLowerCase().includes('mock');

  return (
    <div className="flex min-h-screen bg-slate-50 text-slate-900">
      {/* Sidebar */}
      <aside className="flex w-64 shrink-0 flex-col border-r border-slate-800 bg-slate-950 text-slate-100">
        <div className="border-b border-slate-800/80 px-5 py-5">
          <div className="flex items-center gap-2.5">
            <div className="flex h-9 w-9 items-center justify-center rounded-lg bg-indigo-500/20 text-indigo-400 ring-1 ring-indigo-400/30">
              <ShieldCheck className="h-5 w-5" />
            </div>
            <div>
              <div className="text-sm font-bold tracking-tight text-white">BOVASIG</div>
              <div className="text-[11px] text-slate-400">Operations Console</div>
            </div>
          </div>
        </div>

        <nav className="flex-1 space-y-1 px-3 py-4">
          {navItems.map((item) => {
            const Icon = item.icon;
            const active = activeTab === item.id;
            return (
              <button
                key={item.id}
                onClick={() => onSelectTab(item.id)}
                className={`flex w-full items-center gap-3 rounded-lg px-3 py-2.5 text-left transition ${
                  active
                    ? 'bg-indigo-600 text-white shadow-sm'
                    : 'text-slate-300 hover:bg-slate-900 hover:text-white'
                }`}
              >
                <Icon className="h-4 w-4 shrink-0" />
                <div className="min-w-0">
                  <div className="text-sm font-medium leading-tight">{item.label}</div>
                  <div className={`text-[11px] truncate ${active ? 'text-indigo-100' : 'text-slate-500'}`}>
                    {item.subtitle}
                  </div>
                </div>
              </button>
            );
          })}
        </nav>

        <div className="border-t border-slate-800/80 p-4">
          <div className="mb-3 rounded-lg bg-slate-900/90 p-3">
            <div className="text-xs font-semibold text-white">{user.displayName || user.username}</div>
            <div className="mt-1 flex flex-wrap gap-1">
              {user.roles.map((r) => (
                <span
                  key={r}
                  className="rounded bg-slate-800 px-1.5 py-0.5 text-[10px] font-semibold tracking-wide text-indigo-300"
                >
                  {r}
                </span>
              ))}
            </div>
          </div>
          <button
            onClick={onLogout}
            className="flex w-full items-center justify-center gap-2 rounded-lg border border-slate-800 bg-slate-900 px-3 py-2 text-xs font-medium text-slate-300 hover:bg-slate-800 hover:text-white"
          >
            <LogOut className="h-3.5 w-3.5" />
            Sign Out
          </button>
        </div>
      </aside>

      {/* Main Content */}
      <div className="flex min-w-0 flex-1 flex-col">
        <header className="sticky top-0 z-20 flex items-center justify-between border-b border-slate-200 bg-white/95 px-6 py-3 backdrop-blur">
          <div className="flex items-center gap-3">
            <span className="rounded-md bg-slate-900 px-2.5 py-1 text-xs font-semibold text-white">
              ENV: {user.environment}
            </span>
            <span
              className={`rounded-md border px-2.5 py-1 text-xs font-semibold ${
                isMock
                  ? 'border-amber-200 bg-amber-50 text-amber-800'
                  : 'border-emerald-200 bg-emerald-50 text-emerald-700'
              }`}
            >
              {isMock ? 'MOCK MODE (Local Demo)' : 'LIVE ORACLE'}
            </span>
            {bankingDate && (
              <span className="text-xs text-slate-500">
                Banking Date: <strong className="font-mono text-slate-800">{bankingDate}</strong>
              </span>
            )}
          </div>

          <div className="flex items-center gap-2">
            <button
              onClick={onToggleAutoRefresh}
              className={`inline-flex items-center gap-1.5 rounded-lg border px-3 py-1.5 text-xs font-medium ${
                autoRefresh
                  ? 'border-emerald-200 bg-emerald-50 text-emerald-700'
                  : 'border-slate-200 bg-white text-slate-600'
              }`}
            >
              {autoRefresh ? <Pause className="h-3.5 w-3.5" /> : <Play className="h-3.5 w-3.5" />}
              {autoRefresh ? 'Auto-refresh 5s' : 'Paused'}
            </button>
            <button
              onClick={onManualRefresh}
              className="inline-flex items-center gap-1.5 rounded-lg border border-slate-200 bg-white px-3 py-1.5 text-xs font-medium text-slate-700 hover:bg-slate-50"
            >
              <RefreshCw className="h-3.5 w-3.5" />
              Refresh
            </button>
          </div>
        </header>

        <main className="flex-1 p-6">{children}</main>
      </div>
    </div>
  );
}
