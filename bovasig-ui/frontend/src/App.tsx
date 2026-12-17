import { useState } from 'react';
import { useQuery, useQueryClient } from '@tanstack/react-query';
import { api } from './api/client';
import { Layout, type NavTab } from './components/Layout';
import { DashboardPage } from './pages/DashboardPage';
import { DbJobsPage } from './pages/DbJobsPage';
import { FilesAndConcatPage } from './pages/FilesAndConcatPage';
import { JavaJobsPage } from './pages/JavaJobsPage';
import { LoginPage } from './pages/LoginPage';
import { ParametersPage } from './pages/ParametersPage';
import { ScheduledJobsPage } from './pages/ScheduledJobsPage';

export function App() {
  const qc = useQueryClient();
  const [activeTab, setActiveTab] = useState<NavTab>('dashboard');
  const [autoRefresh, setAutoRefresh] = useState(true);
  const [inspectJavaExecId, setInspectJavaExecId] = useState<string | null>(null);

  const authQuery = useQuery({
    queryKey: ['auth-me'],
    queryFn: api.me,
    retry: false,
  });

  const summaryQuery = useQuery({
    queryKey: ['dashboard-summary'],
    queryFn: api.dashboardSummary,
    enabled: Boolean(authQuery.data?.authenticated),
    refetchInterval: autoRefresh ? 5000 : false,
  });

  if (authQuery.isLoading) {
    return (
      <div className="flex min-h-screen items-center justify-center bg-slate-950 text-sm text-slate-400">
        Connecting to BOVASIG Console...
      </div>
    );
  }

  const user = authQuery.data;
  if (!user || !user.authenticated) {
    return (
      <LoginPage
        activeProfile={user?.activeProfile ?? 'mock'}
        onSuccess={() => {
          qc.invalidateQueries({ queryKey: ['auth-me'] });
        }}
      />
    );
  }

  const roles = user.roles ?? [];
  const canOperate = roles.includes('OPERATOR') || roles.includes('ADMIN');
  const canAdmin = roles.includes('ADMIN');
  const refetchInterval = autoRefresh ? 5000 : false;

  const handleLogout = async () => {
    await api.logout();
    qc.clear();
    qc.invalidateQueries({ queryKey: ['auth-me'] });
  };

  return (
    <Layout
      user={user}
      activeTab={activeTab}
      onSelectTab={setActiveTab}
      autoRefresh={autoRefresh}
      onToggleAutoRefresh={() => setAutoRefresh((v) => !v)}
      onManualRefresh={() => qc.invalidateQueries()}
      onLogout={handleLogout}
      bankingDate={summaryQuery.data?.bankingDate}
    >
      {activeTab === 'dashboard' && (
        <DashboardPage
          refetchInterval={refetchInterval}
          onNavigate={setActiveTab}
          onInspectJavaJob={(execId) => {
            setInspectJavaExecId(execId);
            setActiveTab('file-progress');
          }}
        />
      )}
      {activeTab === 'file-progress' && (
        <FilesAndConcatPage
          canOperate={canOperate}
          defaultEnv={user.environment}
          refetchInterval={refetchInterval}
          initialExecId={inspectJavaExecId}
          onClearInitialExecId={() => setInspectJavaExecId(null)}
        />
      )}
      {activeTab === 'scheduled-jobs' && (
        <ScheduledJobsPage
          canOperate={canOperate}
          canAdmin={canAdmin}
          defaultEnv={user.environment}
          refetchInterval={refetchInterval}
        />
      )}
      {activeTab === 'db-jobs' && (
        <DbJobsPage canOperate={canOperate} refetchInterval={refetchInterval} />
      )}
      {activeTab === 'java-jobs' && (
        <JavaJobsPage
          canOperate={canOperate}
          defaultEnv={user.environment}
          refetchInterval={refetchInterval}
          initialInspectExecId={inspectJavaExecId}
          onClearInitialInspect={() => setInspectJavaExecId(null)}
        />
      )}
      {activeTab === 'parameters' && <ParametersPage canAdmin={canAdmin} />}
    </Layout>
  );
}

export default App;
