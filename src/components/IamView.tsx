import { useMemo, useState } from 'react';
import {
  AlertTriangle,
  ArrowRight,
  CheckCircle2,
  Search,
  ShieldAlert,
  ShieldCheck,
  UserX,
  Wrench,
} from 'lucide-react';
import type { IamData } from '../types';

type IamSubTab = 'i2' | 'i3' | 'i5' | 'i7' | 'i8';

function decisionBadge(decision: string) {
  const lower = decision.toLowerCase();
  if (lower === 'allowed') {
    return (
      <span className="inline-flex rounded-full bg-emerald-50 px-2.5 py-0.5 font-mono text-[11px] font-medium text-emerald-700 border border-emerald-200 dark:bg-emerald-950/60 dark:text-emerald-300 dark:border-emerald-800">
        {decision}
      </span>
    );
  }
  if (lower.includes('explicit')) {
    return (
      <span className="inline-flex rounded-full bg-rose-50 px-2.5 py-0.5 font-mono text-[11px] font-medium text-rose-700 border border-rose-200 dark:bg-rose-950/60 dark:text-rose-300 dark:border-rose-800">
        {decision}
      </span>
    );
  }
  return (
    <span className="inline-flex rounded-full bg-amber-50 px-2.5 py-0.5 font-mono text-[11px] font-medium text-amber-800 border border-amber-200 dark:bg-amber-950/60 dark:text-amber-300 dark:border-amber-800">
      {decision}
    </span>
  );
}

export function IamView({ data }: { data: IamData }) {
  const [subTab, setSubTab] = useState<IamSubTab>('i2');
  const [roleFilter, setRoleFilter] = useState('ALL');
  const [decisionFilter, setDecisionFilter] = useState('ALL');
  const [search, setSearch] = useState('');
  const [workloadFilter, setWorkloadFilter] = useState('ALL');
  const [diffMode, setDiffMode] = useState<'patch' | 'split'>('patch');

  const filteredI2 = useMemo(() => {
    const q = search.trim().toLowerCase();
    return data.i2Matrix.filter((row) => {
      if (roleFilter !== 'ALL' && row.role !== roleFilter) return false;
      if (decisionFilter !== 'ALL' && row.decision !== decisionFilter) return false;
      if (
        q &&
        !row.role.toLowerCase().includes(q) &&
        !row.action.toLowerCase().includes(q) &&
        !row.env.toLowerCase().includes(q)
      ) {
        return false;
      }
      return true;
    });
  }, [data.i2Matrix, roleFilter, decisionFilter, search]);

  const filteredI3 = useMemo(() => {
    return data.i3Matrix.filter((row) => workloadFilter === 'ALL' || row.workload === workloadFilter);
  }, [data.i3Matrix, workloadFilter]);

  const workloads = useMemo(
    () => Array.from(new Set(data.i3Matrix.map((r) => r.workload))),
    [data.i3Matrix],
  );

  const tabs: Array<{ id: IamSubTab; label: string; count: string }> = [
    { id: 'i2', label: 'I2 Persona Matrix', count: `${data.i2Matrix.length}` },
    { id: 'i3', label: 'I3 Workload S3', count: `${data.i3Matrix.length}` },
    { id: 'i5', label: 'I5 ABAC Isolation', count: `${data.i5Matrix.length}` },
    { id: 'i7', label: 'I7 Offboarding & Diff', count: `${data.i7Users.length} users` },
    { id: 'i8', label: 'I8 Incident Fixes', count: `${data.i8Incidents.length}` },
  ];

  return (
    <div className="space-y-5">
      <div className="flex flex-col gap-3 sm:flex-row sm:items-center sm:justify-between">
        <div>
          <h1 className="text-xl font-bold tracking-tight text-slate-900 dark:text-white">
            Track 1 — IAM & Access Control Workbench
          </h1>
          <p className="text-sm text-slate-500 dark:text-slate-400">
            Parsed directly from real AWS IAM Policy Simulator outputs, CSV reports, and Terraform policy patches.
          </p>
        </div>
      </div>

      {/* Sub-navigation */}
      <div className="flex flex-wrap gap-2 border-b border-slate-200 pb-3 dark:border-slate-800">
        {tabs.map((t) => (
          <button
            key={t.id}
            onClick={() => setSubTab(t.id)}
            className={`inline-flex items-center gap-2 rounded-lg px-3.5 py-2 text-xs font-medium transition cursor-pointer ${
              subTab === t.id
                ? 'bg-slate-900 text-white shadow-xs dark:bg-blue-600'
                : 'bg-white text-slate-600 border border-slate-200 hover:bg-slate-50 dark:bg-slate-900 dark:text-slate-300 dark:border-slate-700 dark:hover:bg-slate-800'
            }`}
          >
            <span>{t.label}</span>
            <span
              className={`rounded-full px-1.5 py-0.5 font-mono text-[10px] ${
                subTab === t.id ? 'bg-white/20 text-white' : 'bg-slate-100 text-slate-500 dark:bg-slate-800 dark:text-slate-400'
              }`}
            >
              {t.count}
            </span>
          </button>
        ))}
      </div>

      {/* I2: Persona Matrix */}
      {subTab === 'i2' && (
        <div className="space-y-4">
          {data.i2Deviations.length > 0 && (
            <div className="rounded-xl border border-amber-200 bg-amber-50 p-4 text-xs text-amber-900 dark:border-amber-800 dark:bg-amber-950/40 dark:text-amber-200">
              <div className="flex items-center gap-2 font-semibold mb-1.5">
                <AlertTriangle className="h-4 w-4 text-amber-600 dark:text-amber-400 shrink-0" />
                Documented I2 Lab Scope Deviations (evidence/track-1/I2/I2-completion-report.txt)
              </div>
              <ul className="list-disc pl-5 space-y-1 text-amber-800 dark:text-amber-200/90">
                {data.i2Deviations.map((d, i) => (
                  <li key={i} className="font-mono text-[11px]">{d}</li>
                ))}
              </ul>
            </div>
          )}

          <div className="flex flex-wrap items-center gap-3 rounded-xl border border-slate-200 bg-white p-3.5 shadow-xs dark:border-slate-800 dark:bg-slate-900">
            <div className="relative flex-1 min-w-[200px]">
              <Search className="absolute left-3 top-2.5 h-3.5 w-3.5 text-slate-400" />
              <input
                type="text"
                value={search}
                onChange={(e) => setSearch(e.target.value)}
                placeholder="Filter by action, role, or env..."
                className="w-full rounded-lg border border-slate-200 bg-slate-50 py-1.5 pl-9 pr-3 text-xs text-slate-900 focus:border-blue-500 focus:bg-white focus:outline-none dark:border-slate-700 dark:bg-slate-950 dark:text-slate-100"
              />
            </div>
            <select
              value={roleFilter}
              onChange={(e) => setRoleFilter(e.target.value)}
              className="rounded-lg border border-slate-200 bg-white px-3 py-1.5 text-xs text-slate-700 dark:border-slate-700 dark:bg-slate-950 dark:text-slate-200"
            >
              <option value="ALL">All Roles ({data.i2Roles.length})</option>
              {data.i2Roles.map((r) => (
                <option key={r} value={r}>{r}</option>
              ))}
            </select>
            <select
              value={decisionFilter}
              onChange={(e) => setDecisionFilter(e.target.value)}
              className="rounded-lg border border-slate-200 bg-white px-3 py-1.5 text-xs text-slate-700 dark:border-slate-700 dark:bg-slate-950 dark:text-slate-200"
            >
              <option value="ALL">All Decisions</option>
              <option value="allowed">allowed</option>
              <option value="implicitDeny">implicitDeny</option>
              <option value="explicitDeny">explicitDeny</option>
            </select>
            <span className="text-xs font-mono text-slate-500 dark:text-slate-400">
              {filteredI2.length} rows
            </span>
          </div>

          <div className="overflow-hidden rounded-xl border border-slate-200 bg-white shadow-xs dark:border-slate-800 dark:bg-slate-900">
            <div className="overflow-x-auto max-h-[540px]">
              <table className="min-w-full divide-y divide-slate-200 text-xs dark:divide-slate-800">
                <thead className="sticky top-0 bg-slate-50 z-10 dark:bg-slate-950">
                  <tr>
                    <th className="px-4 py-2.5 text-left font-semibold text-slate-700 dark:text-slate-300">Role</th>
                    <th className="px-4 py-2.5 text-left font-semibold text-slate-700 dark:text-slate-300">Action</th>
                    <th className="px-4 py-2.5 text-left font-semibold text-slate-700 dark:text-slate-300">Env Context</th>
                    <th className="px-4 py-2.5 text-left font-semibold text-slate-700 dark:text-slate-300">Decision</th>
                    <th className="px-4 py-2.5 text-left font-semibold text-slate-700 dark:text-slate-300">Result</th>
                  </tr>
                </thead>
                <tbody className="divide-y divide-slate-100 dark:divide-slate-800">
                  {filteredI2.map((row, i) => (
                    <tr key={`${row.role}-${row.action}-${row.env}-${i}`} className="hover:bg-slate-50/80 dark:hover:bg-slate-800/50">
                      <td className="px-4 py-2 font-mono font-medium text-slate-900 dark:text-slate-100 whitespace-nowrap">{row.role}</td>
                      <td className="px-4 py-2 font-mono text-slate-700 dark:text-slate-300 whitespace-nowrap">{row.action}</td>
                      <td className="px-4 py-2">
                        <span className={`rounded px-2 py-0.5 font-mono text-[11px] ${
                          row.env === 'prod'
                            ? 'bg-rose-50 text-rose-700 border border-rose-200 font-semibold dark:bg-rose-950/60 dark:text-rose-300 dark:border-rose-800'
                            : row.env === 'none'
                            ? 'text-slate-400 dark:text-slate-500'
                            : 'bg-slate-100 text-slate-700 dark:bg-slate-800 dark:text-slate-300'
                        }`}>
                          {row.env}
                        </span>
                      </td>
                      <td className="px-4 py-2 whitespace-nowrap">{decisionBadge(row.decision)}</td>
                      <td className="px-4 py-2 whitespace-nowrap">
                        <span className="inline-flex items-center gap-1 font-mono text-[11px] font-semibold text-emerald-700 dark:text-emerald-400">
                          <CheckCircle2 className="h-3.5 w-3.5" /> {row.result}
                        </span>
                      </td>
                    </tr>
                  ))}
                </tbody>
              </table>
            </div>
          </div>
        </div>
      )}

      {/* I3: Workload Identity S3 Matrix */}
      {subTab === 'i3' && (
        <div className="space-y-4">
          <div className="flex flex-wrap items-center gap-2">
            <button
              onClick={() => setWorkloadFilter('ALL')}
              className={`rounded-lg px-3 py-1.5 text-xs font-medium border cursor-pointer ${
                workloadFilter === 'ALL'
                  ? 'bg-blue-600 text-white border-blue-600'
                  : 'bg-white text-slate-700 border-slate-200 hover:bg-slate-50 dark:bg-slate-900 dark:text-slate-300 dark:border-slate-700 dark:hover:bg-slate-800'
              }`}
            >
              All Workloads
            </button>
            {workloads.map((w) => (
              <button
                key={w}
                onClick={() => setWorkloadFilter(w)}
                className={`rounded-lg px-3 py-1.5 font-mono text-xs font-medium border cursor-pointer ${
                  workloadFilter === w
                    ? 'bg-blue-600 text-white border-blue-600'
                    : 'bg-white text-slate-700 border-slate-200 hover:bg-slate-50 dark:bg-slate-900 dark:text-slate-300 dark:border-slate-700 dark:hover:bg-slate-800'
                }`}
              >
                {w}
              </button>
            ))}
          </div>

          <div className="overflow-hidden rounded-xl border border-slate-200 bg-white shadow-xs dark:border-slate-800 dark:bg-slate-900">
            <div className="overflow-x-auto">
              <table className="min-w-full divide-y divide-slate-200 text-xs dark:divide-slate-800">
                <thead className="bg-slate-50 dark:bg-slate-950">
                  <tr>
                    <th className="px-4 py-2.5 text-left font-semibold text-slate-700 dark:text-slate-300">Workload</th>
                    <th className="px-4 py-2.5 text-left font-semibold text-slate-700 dark:text-slate-300">Test Operation</th>
                    <th className="px-4 py-2.5 text-left font-semibold text-slate-700 dark:text-slate-300">S3 Prefix</th>
                    <th className="px-4 py-2.5 text-left font-semibold text-slate-700 dark:text-slate-300">Decision</th>
                    <th className="px-4 py-2.5 text-left font-semibold text-slate-700 dark:text-slate-300">Result</th>
                  </tr>
                </thead>
                <tbody className="divide-y divide-slate-100 dark:divide-slate-800">
                  {filteredI3.map((row, i) => (
                    <tr key={i} className="hover:bg-slate-50/80 dark:hover:bg-slate-800/50">
                      <td className="px-4 py-2.5 font-mono font-medium text-slate-900 dark:text-slate-100">{row.workload}</td>
                      <td className="px-4 py-2.5 font-mono text-slate-700 dark:text-slate-300">{row.test}</td>
                      <td className="px-4 py-2.5 font-mono text-blue-700 dark:text-blue-400">{row.prefix === '*' ? '*' : `${row.prefix}/`}</td>
                      <td className="px-4 py-2.5">{decisionBadge(row.decision)}</td>
                      <td className="px-4 py-2.5">
                        <span className="inline-flex items-center gap-1 font-mono text-[11px] font-semibold text-emerald-700 dark:text-emerald-400">
                          <CheckCircle2 className="h-3.5 w-3.5" /> {row.result}
                        </span>
                      </td>
                    </tr>
                  ))}
                </tbody>
              </table>
            </div>
          </div>
        </div>
      )}

      {/* I5: ABAC Matrix */}
      {subTab === 'i5' && (
        <div className="space-y-4">
          <div className="rounded-xl border border-blue-200 bg-blue-50/70 p-4 text-xs text-blue-900 dark:border-blue-800 dark:bg-blue-950/40 dark:text-blue-200">
            <div className="flex items-center gap-2 font-semibold">
              <ShieldCheck className="h-4 w-4 text-blue-600 dark:text-blue-400" />
              Tag-based Isolation Rule: <code className="font-mono bg-white/80 px-1.5 py-0.5 rounded border border-blue-200 dark:bg-slate-900 dark:border-blue-800">${'{aws:PrincipalTag/Squad}'} == ${'{aws:ResourceTag/Squad}'}</code>
            </div>
            <p className="mt-1 text-blue-800 dark:text-blue-200/90">
              Developers cannot escalate privileges by modifying their own <code className="font-mono">iam:TagUser</code> or EC2 <code className="font-mono">ec2:CreateTags</code> Squad tags — both are blocked via <code className="font-mono">explicitDeny</code>.
            </p>
          </div>

          <div className="overflow-hidden rounded-xl border border-slate-200 bg-white shadow-xs dark:border-slate-800 dark:bg-slate-900">
            <div className="overflow-x-auto">
              <table className="min-w-full divide-y divide-slate-200 text-xs dark:divide-slate-800">
                <thead className="bg-slate-50 dark:bg-slate-950">
                  <tr>
                    <th className="px-4 py-2.5 text-left font-semibold text-slate-700 dark:text-slate-300">Scenario</th>
                    <th className="px-4 py-2.5 text-left font-semibold text-slate-700 dark:text-slate-300">Principal Squad</th>
                    <th className="px-4 py-2.5 text-left font-semibold text-slate-700 dark:text-slate-300">Action</th>
                    <th className="px-4 py-2.5 text-left font-semibold text-slate-700 dark:text-slate-300">Decision</th>
                    <th className="px-4 py-2.5 text-left font-semibold text-slate-700 dark:text-slate-300">Result</th>
                  </tr>
                </thead>
                <tbody className="divide-y divide-slate-100 dark:divide-slate-800">
                  {data.i5Matrix.map((row, i) => (
                    <tr key={i} className="hover:bg-slate-50/80 dark:hover:bg-slate-800/50">
                      <td className="px-4 py-2.5 font-medium text-slate-900 dark:text-slate-100">{row.scenario}</td>
                      <td className="px-4 py-2.5 font-mono text-slate-700 dark:text-slate-300">{row.principal}</td>
                      <td className="px-4 py-2.5 font-mono text-slate-700 dark:text-slate-300">{row.action}</td>
                      <td className="px-4 py-2.5">{decisionBadge(row.decision)}</td>
                      <td className="px-4 py-2.5">
                        <span className="inline-flex items-center gap-1 font-mono text-[11px] font-semibold text-emerald-700 dark:text-emerald-400">
                          <CheckCircle2 className="h-3.5 w-3.5" /> {row.result}
                        </span>
                      </td>
                    </tr>
                  ))}
                </tbody>
              </table>
            </div>
          </div>
        </div>
      )}

      {/* I7: Offboarding & Policy Shrink Diff */}
      {subTab === 'i7' && (
        <div className="space-y-5">
          <div className="rounded-xl border border-slate-200 bg-white shadow-xs overflow-hidden dark:border-slate-800 dark:bg-slate-900">
            <div className="flex items-center justify-between border-b border-slate-200 bg-slate-50 px-5 py-3 dark:border-slate-800 dark:bg-slate-950/50">
              <div className="flex items-center gap-2 text-sm font-semibold text-slate-900 dark:text-white">
                <UserX className="h-4 w-4 text-rose-600 dark:text-rose-400" />
                IAM Credential Report (evidence/track-1/I7/iam-credential-report.csv)
              </div>
              <span className="text-xs text-slate-500 font-mono dark:text-slate-400">{data.i7Users.length} identities</span>
            </div>
            <div className="overflow-x-auto">
              <table className="min-w-full divide-y divide-slate-200 text-xs dark:divide-slate-800">
                <thead className="bg-slate-50/60 dark:bg-slate-950">
                  <tr>
                    <th className="px-4 py-2.5 text-left font-semibold text-slate-700 dark:text-slate-300">User</th>
                    <th className="px-4 py-2.5 text-left font-semibold text-slate-700 dark:text-slate-300">MFA Active</th>
                    <th className="px-4 py-2.5 text-left font-semibold text-slate-700 dark:text-slate-300">Password</th>
                    <th className="px-4 py-2.5 text-left font-semibold text-slate-700 dark:text-slate-300">Access Key 1</th>
                    <th className="px-4 py-2.5 text-left font-semibold text-slate-700 dark:text-slate-300">Last Service</th>
                    <th className="px-4 py-2.5 text-left font-semibold text-slate-700 dark:text-slate-300">Created</th>
                  </tr>
                </thead>
                <tbody className="divide-y divide-slate-100 dark:divide-slate-800">
                  {data.i7Users.map((u) => (
                    <tr key={u.user} className={u.user === 'rahbar-contractor-01' ? 'bg-rose-50/40 dark:bg-rose-950/30' : 'hover:bg-slate-50/60 dark:hover:bg-slate-800/40'}>
                      <td className="px-4 py-2 font-mono font-medium text-slate-900 dark:text-slate-100">
                        {u.user}
                        {u.user === 'rahbar-contractor-01' && (
                          <span className="ml-2 rounded bg-rose-100 px-1.5 py-0.5 text-[10px] font-sans font-semibold text-rose-700 dark:bg-rose-900/60 dark:text-rose-200">
                            Offboarded
                          </span>
                        )}
                      </td>
                      <td className="px-4 py-2 font-mono">
                        <span className={u.mfaActive ? 'text-emerald-700 font-semibold dark:text-emerald-400' : 'text-slate-400 dark:text-slate-500'}>
                          {u.mfaActive ? 'true' : 'false'}
                        </span>
                      </td>
                      <td className="px-4 py-2 font-mono text-slate-600 dark:text-slate-300">{u.passwordEnabled ? 'true' : 'false'}</td>
                      <td className="px-4 py-2 font-mono">
                        <span className={u.accessKey1Active ? 'text-amber-700 font-semibold dark:text-amber-400' : 'text-slate-400 dark:text-slate-500'}>
                          {u.accessKey1Active ? 'active' : 'inactive'}
                        </span>
                      </td>
                      <td className="px-4 py-2 font-mono text-slate-600 dark:text-slate-300">{u.accessKey1LastUsedService}</td>
                      <td className="px-4 py-2 font-mono text-slate-500 dark:text-slate-400">{u.created.slice(0, 10)}</td>
                    </tr>
                  ))}
                </tbody>
              </table>
            </div>
          </div>

          <div className="rounded-xl border border-slate-200 bg-white shadow-xs overflow-hidden dark:border-slate-800 dark:bg-slate-900">
            <div className="flex flex-wrap items-center justify-between gap-2 border-b border-slate-200 bg-slate-50 px-5 py-3 dark:border-slate-800 dark:bg-slate-950/50">
              <div className="flex items-center gap-2 text-sm font-semibold text-slate-900 dark:text-white">
                <ShieldAlert className="h-4 w-4 text-emerald-600 dark:text-emerald-400" />
                Least-Privilege Policy Shrink Diff
              </div>
              <div className="flex rounded-lg border border-slate-200 bg-white p-0.5 text-xs dark:border-slate-700 dark:bg-slate-900">
                <button
                  onClick={() => setDiffMode('patch')}
                  className={`rounded-md px-2.5 py-1 font-medium cursor-pointer ${diffMode === 'patch' ? 'bg-slate-900 text-white dark:bg-blue-600' : 'text-slate-600 dark:text-slate-300'}`}
                >
                  Unified Patch
                </button>
                <button
                  onClick={() => setDiffMode('split')}
                  className={`rounded-md px-2.5 py-1 font-medium cursor-pointer ${diffMode === 'split' ? 'bg-slate-900 text-white dark:bg-blue-600' : 'text-slate-600 dark:text-slate-300'}`}
                >
                  Before / After JSON
                </button>
              </div>
            </div>
            {diffMode === 'patch' ? (
              <pre className="overflow-x-auto bg-slate-950 p-4 font-mono text-xs leading-relaxed">
                {data.i7DiffPatch.split(/\r?\n/).map((line, i) => {
                  const cls = line.startsWith('+') && !line.startsWith('+++')
                    ? 'bg-emerald-950/70 text-emerald-300'
                    : line.startsWith('-') && !line.startsWith('---')
                    ? 'bg-rose-950/70 text-rose-300'
                    : line.startsWith('@@')
                    ? 'text-sky-400'
                    : 'text-slate-300';
                  return (
                    <div key={i} className={`px-2 ${cls}`}>
                      {line || ' '}
                    </div>
                  );
                })}
              </pre>
            ) : (
              <div className="grid grid-cols-1 lg:grid-cols-2 divide-y lg:divide-y-0 lg:divide-x divide-slate-200 dark:divide-slate-800">
                <div>
                  <div className="bg-rose-50 px-4 py-2 text-xs font-semibold text-rose-800 border-b border-rose-200 dark:bg-rose-950/50 dark:text-rose-200 dark:border-rose-900">
                    Before (Overly Broad: s3:*, ec2:*)
                  </div>
                  <pre className="overflow-x-auto bg-slate-950 p-4 font-mono text-xs text-rose-200 leading-relaxed">
                    {data.i7BeforeJson}
                  </pre>
                </div>
                <div>
                  <div className="bg-emerald-50 px-4 py-2 text-xs font-semibold text-emerald-800 border-b border-emerald-200 dark:bg-emerald-950/50 dark:text-emerald-200 dark:border-emerald-900">
                    After (Scoped Describe + reports/* Read)
                  </div>
                  <pre className="overflow-x-auto bg-slate-950 p-4 font-mono text-xs text-emerald-200 leading-relaxed">
                    {data.i7AfterJson}
                  </pre>
                </div>
              </div>
            )}
          </div>
        </div>
      )}

      {/* I8: Incident Fixes */}
      {subTab === 'i8' && (
        <div className="grid grid-cols-1 gap-4 md:grid-cols-2">
          {data.i8Incidents.map((inc) => (
            <div key={inc.id} className="rounded-xl border border-slate-200 bg-white p-5 shadow-xs dark:border-slate-800 dark:bg-slate-900">
              <div className="flex items-start justify-between gap-2">
                <div className="flex items-center gap-2">
                  <span className="rounded-lg bg-slate-900 px-2 py-0.5 font-mono text-[11px] font-semibold text-white dark:bg-blue-600">
                    {inc.id}
                  </span>
                  <h3 className="text-sm font-semibold text-slate-900 dark:text-white">{inc.title}</h3>
                </div>
                <Wrench className="h-4 w-4 text-emerald-600 dark:text-emerald-400 shrink-0" />
              </div>
              <div className="mt-4 flex flex-col sm:flex-row sm:items-center gap-2 text-xs">
                <div className="flex-1 rounded-lg border border-rose-200 bg-rose-50 px-3 py-2 dark:border-rose-900 dark:bg-rose-950/40">
                  <div className="text-[10px] font-semibold uppercase tracking-wide text-rose-600 dark:text-rose-400">Broken</div>
                  <div className="mt-0.5 font-mono font-medium text-rose-900 dark:text-rose-200 break-all">{inc.broken}</div>
                </div>
                <ArrowRight className="h-4 w-4 text-slate-400 shrink-0 self-center rotate-90 sm:rotate-0" />
                <div className="flex-1 rounded-lg border border-emerald-200 bg-emerald-50 px-3 py-2 dark:border-emerald-900 dark:bg-emerald-950/40">
                  <div className="text-[10px] font-semibold uppercase tracking-wide text-emerald-600 dark:text-emerald-400">Fixed</div>
                  <div className="mt-0.5 font-mono font-medium text-emerald-900 dark:text-emerald-200 break-all">{inc.fixed}</div>
                </div>
              </div>
            </div>
          ))}
        </div>
      )}
    </div>
  );
}
