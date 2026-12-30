import {
  AlertTriangle,
  ArrowUpRight,
  Boxes,
  CheckCircle2,
  FileCode2,
  GitBranch,
  GraduationCap,
  Layers,
  Map,
  Network,
  ShieldCheck,
} from 'lucide-react';
import type { OverviewData } from '../types';

export type NavTab =
  | 'overview'
  | 'terraform'
  | 'hcl-guide'
  | 'iam'
  | 'networking'
  | 'diagrams'
  | 'explorer'
  | 'docs'
  | 'roadmap';

interface OverviewViewProps {
  data: OverviewData;
  onNavigate: (tab: NavTab, targetPath?: string) => void;
}

export function OverviewView({ data, onNavigate }: OverviewViewProps) {
  const track1Tasks = data.tasks.filter((t) => t.track === 'track-1');
  const track2Tasks = data.tasks.filter((t) => t.track === 'track-2');

  const kpis = [
    {
      label: 'IAM Persona Matrix',
      value: `${data.stats.iamMatrixPassed}/${data.stats.iamMatrixTotal}`,
      sub: '5 roles simulated · PASS',
      icon: ShieldCheck,
      tone: 'text-emerald-700 bg-emerald-50 border-emerald-200 dark:text-emerald-300 dark:bg-emerald-950/60 dark:border-emerald-800',
      tab: 'iam' as NavTab,
    },
    {
      label: 'Workload S3 Tests',
      value: `${data.stats.workloadTestsPassed}/${data.stats.workloadTestsTotal}`,
      sub: 'Prefix-scoped roles (I3)',
      icon: CheckCircle2,
      tone: 'text-blue-700 bg-blue-50 border-blue-200 dark:text-blue-300 dark:bg-blue-950/60 dark:border-blue-800',
      tab: 'iam' as NavTab,
    },
    {
      label: 'VPC Subnet Layout',
      value: `${data.stats.subnetsCount} Subnets`,
      sub: `${data.stats.azCount} AZs · ${data.vpcCidr}`,
      icon: Network,
      tone: 'text-indigo-700 bg-indigo-50 border-indigo-200 dark:text-indigo-300 dark:bg-indigo-950/60 dark:border-indigo-800',
      tab: 'networking' as NavTab,
    },
    {
      label: 'Terraform Modules',
      value: `${data.stats.terraformModules}`,
      sub: `${data.stats.terraformEnvironments} envs · ${data.stats.mermaidDiagrams} diagrams`,
      icon: Layers,
      tone: 'text-slate-700 bg-slate-100 border-slate-200 dark:text-slate-200 dark:bg-slate-800 dark:border-slate-700',
      tab: 'terraform' as NavTab,
    },
  ];

  const statusBadge = (status: string) => {
    if (status === 'verified') {
      return (
        <span className="inline-flex items-center gap-1 rounded-full bg-emerald-50 px-2.5 py-0.5 text-[11px] font-medium text-emerald-700 border border-emerald-200 dark:bg-emerald-950/60 dark:text-emerald-300 dark:border-emerald-800">
          <CheckCircle2 className="h-3 w-3" /> Verified
        </span>
      );
    }
    if (status === 'partial') {
      return (
        <span className="inline-flex items-center gap-1 rounded-full bg-amber-50 px-2.5 py-0.5 text-[11px] font-medium text-amber-800 border border-amber-200 dark:bg-amber-950/60 dark:text-amber-300 dark:border-amber-800">
          <AlertTriangle className="h-3 w-3" /> Deviation Noted
        </span>
      );
    }
    return (
      <span className="inline-flex items-center gap-1 rounded-full bg-slate-100 px-2.5 py-0.5 text-[11px] font-medium text-slate-600 border border-slate-200 dark:bg-slate-800 dark:text-slate-300 dark:border-slate-700">
        Documented
      </span>
    );
  };

  return (
    <div className="space-y-6">
      {/* Architecture Banner */}
      <div className="rounded-xl border border-slate-200 bg-white p-6 shadow-xs dark:border-slate-800 dark:bg-slate-900">
        <div className="flex flex-col gap-4 lg:flex-row lg:items-center lg:justify-between">
          <div>
            <div className="mb-1.5 flex flex-wrap items-center gap-2 text-xs font-medium text-slate-500 dark:text-slate-400">
              <span className="inline-flex items-center gap-1 font-mono text-slate-700 dark:text-slate-200">
                <GitBranch className="h-3.5 w-3.5 text-slate-400" />
                JackTheProgrammer/aws-architect-project
              </span>
              <span className="text-slate-300 dark:text-slate-600">•</span>
              <span>Terraform HCL Analyzer & Evidence Console</span>
            </div>
            <h1 className="text-2xl font-bold tracking-tight text-slate-900 dark:text-white">
              {data.projectName}
            </h1>
            <p className="mt-1 text-sm text-slate-600 max-w-2xl dark:text-slate-400">
              Inspect parsed Terraform modules, learn HCL concepts from real repository snippets, cross-link code to AWS CLI verification evidence, and explore Track 1 IAM & Track 2 3-AZ VPC architecture.
            </p>
            <div className="mt-4 flex flex-wrap gap-2">
              <button
                onClick={() => onNavigate('terraform')}
                className="inline-flex items-center gap-1.5 rounded-lg bg-slate-900 px-3.5 py-2 text-xs font-semibold text-white hover:bg-slate-800 cursor-pointer dark:bg-blue-600 dark:hover:bg-blue-500"
              >
                <Boxes className="h-3.5 w-3.5" /> Open HCL Analyzer
              </button>
              <button
                onClick={() => onNavigate('hcl-guide')}
                className="inline-flex items-center gap-1.5 rounded-lg border border-slate-200 bg-white px-3.5 py-2 text-xs font-semibold text-slate-700 hover:bg-slate-50 cursor-pointer dark:border-slate-700 dark:bg-slate-800 dark:text-slate-200 dark:hover:bg-slate-700"
              >
                <GraduationCap className="h-3.5 w-3.5" /> HCL Concept Guide
              </button>
              <button
                onClick={() => onNavigate('roadmap')}
                className="inline-flex items-center gap-1.5 rounded-lg border border-slate-200 bg-white px-3.5 py-2 text-xs font-semibold text-slate-700 hover:bg-slate-50 cursor-pointer dark:border-slate-700 dark:bg-slate-800 dark:text-slate-200 dark:hover:bg-slate-700"
              >
                <Map className="h-3.5 w-3.5" /> Track 3 Roadmap
              </button>
            </div>
          </div>
          <div className="grid grid-cols-2 gap-2.5 rounded-lg border border-slate-200 bg-slate-50 p-3.5 text-xs shrink-0 dark:border-slate-800 dark:bg-slate-950/70">
            <div>
              <div className="text-slate-500 dark:text-slate-400">AWS Account</div>
              <div className="font-mono font-semibold text-slate-900 dark:text-slate-100">{data.accountId}</div>
            </div>
            <div>
              <div className="text-slate-500 dark:text-slate-400">Region</div>
              <div className="font-mono font-semibold text-slate-900 dark:text-slate-100">{data.region}</div>
            </div>
            <div>
              <div className="text-slate-500 dark:text-slate-400">VPC ID</div>
              <div className="font-mono font-semibold text-slate-900 dark:text-slate-100">{data.vpcId}</div>
            </div>
            <div>
              <div className="text-slate-500 dark:text-slate-400">IPv6 /56</div>
              <div className="font-mono font-semibold text-slate-900 dark:text-slate-100 truncate">{data.ipv6Cidr}</div>
            </div>
          </div>
        </div>
      </div>

      {/* KPI Grid */}
      <div className="grid grid-cols-1 gap-4 sm:grid-cols-2 xl:grid-cols-4">
        {kpis.map((kpi) => {
          const Icon = kpi.icon;
          return (
            <button
              key={kpi.label}
              onClick={() => onNavigate(kpi.tab)}
              className="group flex flex-col justify-between rounded-xl border border-slate-200 bg-white p-5 text-left shadow-xs transition hover:border-slate-300 hover:shadow-sm cursor-pointer dark:border-slate-800 dark:bg-slate-900 dark:hover:border-slate-700"
            >
              <div className="flex items-start justify-between">
                <div className="text-xs font-medium text-slate-500 dark:text-slate-400">{kpi.label}</div>
                <span className={`rounded-lg border p-2 ${kpi.tone}`}>
                  <Icon className="h-4 w-4" />
                </span>
              </div>
              <div className="mt-3">
                <div className="text-2xl font-bold tracking-tight text-slate-900 font-mono dark:text-white">
                  {kpi.value}
                </div>
                <div className="mt-1 flex items-center justify-between text-xs text-slate-500 dark:text-slate-400">
                  <span>{kpi.sub}</span>
                  <ArrowUpRight className="h-3.5 w-3.5 text-slate-300 transition group-hover:text-blue-600 dark:text-slate-600 dark:group-hover:text-blue-400" />
                </div>
              </div>
            </button>
          );
        })}
      </div>

      {/* Track 1 & Track 2 Task Boards */}
      <div className="grid grid-cols-1 gap-6 lg:grid-cols-2">
        <div className="rounded-xl border border-slate-200 bg-white shadow-xs overflow-hidden dark:border-slate-800 dark:bg-slate-900">
          <div className="flex items-center justify-between border-b border-slate-200 bg-slate-50/70 px-5 py-3.5 dark:border-slate-800 dark:bg-slate-950/50">
            <div className="flex items-center gap-2">
              <ShieldCheck className="h-4 w-4 text-blue-600 dark:text-blue-400" />
              <h2 className="text-sm font-semibold text-slate-900 dark:text-white">Track 1 — IAM & Access Control</h2>
            </div>
            <button
              onClick={() => onNavigate('iam')}
              className="text-xs font-medium text-blue-700 hover:underline cursor-pointer dark:text-blue-400"
            >
              Open Workbench →
            </button>
          </div>
          <div className="divide-y divide-slate-100 dark:divide-slate-800">
            {track1Tasks.map((t) => (
              <div key={t.id} className="flex items-start justify-between gap-4 px-5 py-3.5 hover:bg-slate-50/60 dark:hover:bg-slate-800/40">
                <div className="min-w-0">
                  <div className="flex items-center gap-2">
                    <span className="rounded bg-slate-900 px-1.5 py-0.5 font-mono text-[11px] font-semibold text-white dark:bg-blue-600">
                      {t.id}
                    </span>
                    <span className="text-sm font-medium text-slate-900 truncate dark:text-slate-100">{t.title}</span>
                  </div>
                  {t.note && (
                    <p className="mt-1 text-xs text-amber-700 dark:text-amber-300">{t.note}</p>
                  )}
                  <div className="mt-1.5 flex items-center gap-3 text-[11px] text-slate-500 dark:text-slate-400">
                    <span>{t.evidenceCount} evidence file{t.evidenceCount !== 1 ? 's' : ''}</span>
                    {t.designPath && (
                      <button
                        onClick={() => onNavigate('explorer', t.designPath)}
                        className="inline-flex items-center gap-1 text-slate-600 hover:text-blue-700 cursor-pointer dark:text-slate-300 dark:hover:text-blue-400"
                      >
                        <FileCode2 className="h-3 w-3" /> Source
                      </button>
                    )}
                    {t.hasDiagram && (
                      <button
                        onClick={() => onNavigate('diagrams')}
                        className="text-blue-600 hover:underline cursor-pointer dark:text-blue-400"
                      >
                        Diagram
                      </button>
                    )}
                  </div>
                </div>
                <div className="shrink-0">{statusBadge(t.status)}</div>
              </div>
            ))}
          </div>
        </div>

        <div className="rounded-xl border border-slate-200 bg-white shadow-xs overflow-hidden dark:border-slate-800 dark:bg-slate-900">
          <div className="flex items-center justify-between border-b border-slate-200 bg-slate-50/70 px-5 py-3.5 dark:border-slate-800 dark:bg-slate-950/50">
            <div className="flex items-center gap-2">
              <Network className="h-4 w-4 text-indigo-600 dark:text-indigo-400" />
              <h2 className="text-sm font-semibold text-slate-900 dark:text-white">Track 2 — VPC Networking & Perimeter</h2>
            </div>
            <button
              onClick={() => onNavigate('networking')}
              className="text-xs font-medium text-indigo-700 hover:underline cursor-pointer dark:text-indigo-400"
            >
              Inspect VPC →
            </button>
          </div>
          <div className="divide-y divide-slate-100 dark:divide-slate-800">
            {track2Tasks.map((t) => (
              <div key={t.id} className="flex items-start justify-between gap-4 px-5 py-3.5 hover:bg-slate-50/60 dark:hover:bg-slate-800/40">
                <div className="min-w-0">
                  <div className="flex items-center gap-2">
                    <span className="rounded bg-indigo-900 px-1.5 py-0.5 font-mono text-[11px] font-semibold text-white dark:bg-indigo-600">
                      {t.id}
                    </span>
                    <span className="text-sm font-medium text-slate-900 truncate dark:text-slate-100">{t.title}</span>
                  </div>
                  <div className="mt-1.5 flex items-center gap-3 text-[11px] text-slate-500 dark:text-slate-400">
                    <span>{t.evidenceCount} evidence file{t.evidenceCount !== 1 ? 's' : ''}</span>
                    {t.designPath && (
                      <button
                        onClick={() => onNavigate('explorer', t.designPath)}
                        className="inline-flex items-center gap-1 text-slate-600 hover:text-indigo-700 cursor-pointer dark:text-slate-300 dark:hover:text-indigo-400"
                      >
                        <FileCode2 className="h-3 w-3" /> Source
                      </button>
                    )}
                    {t.hasDiagram && (
                      <button
                        onClick={() => onNavigate('diagrams')}
                        className="text-indigo-600 hover:underline cursor-pointer dark:text-indigo-400"
                      >
                        Diagram
                      </button>
                    )}
                  </div>
                </div>
                <div className="shrink-0">{statusBadge(t.status)}</div>
              </div>
            ))}
          </div>
        </div>
      </div>
    </div>
  );
}
