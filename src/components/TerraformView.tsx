import { useMemo, useState } from 'react';
import {
  ArrowUpRight,
  Boxes,
  CheckCircle2,
  Clock,
  FileCode2,
  GitBranch,
  Layers,
  Link2,
  Search,
  SlidersHorizontal,
} from 'lucide-react';
import type { TerraformAnalysisData, TerraformUnit } from '../types';

interface TerraformViewProps {
  data: TerraformAnalysisData;
  onOpenFile: (path: string, line?: number) => void;
}

type DetailTab = 'resources' | 'variables' | 'outputs' | 'data' | 'files';

export function TerraformView({ data, onOpenFile }: TerraformViewProps) {
  const [kind, setKind] = useState<'module' | 'environment'>('module');
  const [showPlanned, setShowPlanned] = useState(true);
  const [search, setSearch] = useState('');
  const [selectedId, setSelectedId] = useState<string>(data.modules[0]?.id || '');
  const [detailTab, setDetailTab] = useState<DetailTab>('resources');

  const list = kind === 'module' ? data.modules : data.environments;
  const filteredUnits = useMemo(() => {
    const q = search.trim().toLowerCase();
    return list.filter((u) => {
      if (!showPlanned && u.status === 'planned') return false;
      if (!q) return true;
      return (
        u.name.toLowerCase().includes(q) ||
        u.resources.some((r) => `${r.type}.${r.name}`.toLowerCase().includes(q)) ||
        u.variables.some((v) => v.name.toLowerCase().includes(q))
      );
    });
  }, [list, showPlanned, search]);

  const active: TerraformUnit | undefined =
    filteredUnits.find((u) => u.id === selectedId) || filteredUnits[0];

  const switchKind = (next: 'module' | 'environment') => {
    setKind(next);
    const first = (next === 'module' ? data.modules : data.environments)[0];
    if (first) setSelectedId(first.id);
    setDetailTab(next === 'environment' && first && first.moduleCalls.length > 0 && first.resources.length === 0 ? 'files' : 'resources');
  };

  return (
    <div className="space-y-5">
      <div className="flex flex-col gap-3 sm:flex-row sm:items-center sm:justify-between">
        <div>
          <h1 className="text-xl font-bold tracking-tight text-slate-900 dark:text-white">
            Terraform HCL Analyzer
          </h1>
          <p className="text-sm text-slate-500 dark:text-slate-400">
            Live parsed inventory of resources, variables, outputs, data sources, and module calls from your `.tf` files.
          </p>
        </div>
        <div className="flex rounded-lg border border-slate-200 bg-white p-0.5 text-xs dark:border-slate-700 dark:bg-slate-900">
          <button
            onClick={() => switchKind('module')}
            className={`rounded-md px-3 py-1.5 font-medium cursor-pointer transition ${
              kind === 'module'
                ? 'bg-slate-900 text-white dark:bg-blue-600'
                : 'text-slate-600 hover:text-slate-900 dark:text-slate-300 dark:hover:text-white'
            }`}
          >
            Modules ({data.totals.implementedModules}/{data.modules.length})
          </button>
          <button
            onClick={() => switchKind('environment')}
            className={`rounded-md px-3 py-1.5 font-medium cursor-pointer transition ${
              kind === 'environment'
                ? 'bg-slate-900 text-white dark:bg-blue-600'
                : 'text-slate-600 hover:text-slate-900 dark:text-slate-300 dark:hover:text-white'
            }`}
          >
            Environments ({data.totals.implementedEnvs}/{data.environments.length})
          </button>
        </div>
      </div>

      {/* Summary Metrics */}
      <div className="grid grid-cols-2 gap-3 lg:grid-cols-5">
        {[
          { label: 'Resources', value: data.totals.resources, tone: 'text-indigo-700 dark:text-indigo-300' },
          { label: 'Variables', value: data.totals.variables, tone: 'text-sky-700 dark:text-sky-300' },
          { label: 'Outputs', value: data.totals.outputs, tone: 'text-emerald-700 dark:text-emerald-300' },
          { label: 'Data Sources', value: data.totals.dataSources, tone: 'text-amber-700 dark:text-amber-300' },
          { label: 'Module Calls', value: data.totals.moduleCalls, tone: 'text-violet-700 dark:text-violet-300' },
        ].map((m) => (
          <div
            key={m.label}
            className="rounded-xl border border-slate-200 bg-white px-4 py-3 shadow-xs dark:border-slate-800 dark:bg-slate-900"
          >
            <div className="text-[11px] font-medium text-slate-500 dark:text-slate-400">{m.label}</div>
            <div className={`mt-1 font-mono text-2xl font-bold ${m.tone}`}>{m.value}</div>
          </div>
        ))}
      </div>

      <div className="grid grid-cols-1 gap-5 lg:grid-cols-[310px_1fr]">
        {/* Left List */}
        <div className="rounded-xl border border-slate-200 bg-white shadow-xs overflow-hidden self-start dark:border-slate-800 dark:bg-slate-900">
          <div className="border-b border-slate-200 bg-slate-50 p-3 space-y-2.5 dark:border-slate-800 dark:bg-slate-900/80">
            <div className="relative">
              <Search className="absolute left-2.5 top-2 h-3.5 w-3.5 text-slate-400" />
              <input
                type="text"
                value={search}
                onChange={(e) => setSearch(e.target.value)}
                placeholder={`Filter ${kind}s or resources...`}
                className="w-full rounded-lg border border-slate-200 bg-white py-1.5 pl-8 pr-3 text-xs text-slate-900 focus:border-blue-500 focus:outline-none dark:border-slate-700 dark:bg-slate-950 dark:text-slate-100"
              />
            </div>
            <label className="inline-flex items-center gap-1.5 text-[11px] text-slate-600 cursor-pointer dark:text-slate-400">
              <input
                type="checkbox"
                checked={showPlanned}
                onChange={(e) => setShowPlanned(e.target.checked)}
                className="rounded border-slate-300"
              />
              Show planned empty scaffolds
            </label>
          </div>
          <div className="divide-y divide-slate-100 max-h-[600px] overflow-y-auto dark:divide-slate-800">
            {filteredUnits.map((u) => {
              const selected = active?.id === u.id;
              return (
                <button
                  key={u.id}
                  onClick={() => {
                    setSelectedId(u.id);
                    setDetailTab('resources');
                  }}
                  className={`w-full px-4 py-3 text-left transition cursor-pointer ${
                    selected
                      ? 'bg-blue-50/80 border-l-2 border-l-blue-600 dark:bg-blue-950/50 dark:border-l-blue-400'
                      : 'hover:bg-slate-50 dark:hover:bg-slate-800/60'
                  }`}
                >
                  <div className="flex items-center justify-between gap-2">
                    <span className="inline-flex items-center gap-1.5 text-xs font-semibold text-slate-900 dark:text-slate-100">
                      {u.kind === 'module' ? (
                        <Boxes className="h-3.5 w-3.5 text-indigo-500" />
                      ) : (
                        <Layers className="h-3.5 w-3.5 text-sky-500" />
                      )}
                      {u.name}
                    </span>
                    {u.status === 'implemented' ? (
                      <span className="inline-flex items-center gap-1 rounded-full bg-emerald-50 px-2 py-0.5 text-[10px] font-medium text-emerald-700 border border-emerald-200 dark:bg-emerald-950/60 dark:text-emerald-300 dark:border-emerald-800">
                        <CheckCircle2 className="h-2.5 w-2.5" /> Active
                      </span>
                    ) : (
                      <span className="inline-flex items-center gap-1 rounded-full bg-slate-100 px-2 py-0.5 text-[10px] font-medium text-slate-500 border border-slate-200 dark:bg-slate-800 dark:text-slate-400 dark:border-slate-700">
                        <Clock className="h-2.5 w-2.5" /> Planned
                      </span>
                    )}
                  </div>
                  <div className="mt-1.5 flex items-center gap-3 font-mono text-[10px] text-slate-500 dark:text-slate-400">
                    <span>{u.resources.length} res</span>
                    <span>{u.variables.length} var</span>
                    <span>{u.outputs.length} out</span>
                    {u.moduleCalls.length > 0 && <span>{u.moduleCalls.length} mod</span>}
                  </div>
                </button>
              );
            })}
          </div>
        </div>

        {/* Right Detail Panel */}
        {active && (
          <div className="space-y-4">
            <div className="rounded-xl border border-slate-200 bg-white p-5 shadow-xs dark:border-slate-800 dark:bg-slate-900">
              <div className="flex flex-wrap items-start justify-between gap-3">
                <div>
                  <div className="font-mono text-[11px] text-slate-500 dark:text-slate-400">
                    {active.dir}/
                  </div>
                  <h2 className="mt-0.5 text-lg font-bold text-slate-900 dark:text-white flex items-center gap-2">
                    {active.name}
                    <span className="rounded bg-slate-100 px-2 py-0.5 text-[11px] font-medium text-slate-600 capitalize dark:bg-slate-800 dark:text-slate-300">
                      {active.kind}
                    </span>
                  </h2>
                </div>
                {active.readmePath && (
                  <button
                    onClick={() => onOpenFile(active.readmePath!)}
                    className="inline-flex items-center gap-1.5 rounded-lg border border-slate-200 bg-white px-3 py-1.5 text-xs font-medium text-slate-700 hover:bg-slate-50 cursor-pointer dark:border-slate-700 dark:bg-slate-800 dark:text-slate-200 dark:hover:bg-slate-700"
                  >
                    <FileCode2 className="h-3.5 w-3.5" /> Module README
                  </button>
                )}
              </div>

              {active.patterns.length > 0 && (
                <div className="mt-3 flex flex-wrap items-center gap-1.5">
                  <span className="inline-flex items-center gap-1 text-[11px] text-slate-500 mr-1 dark:text-slate-400">
                    <SlidersHorizontal className="h-3 w-3" /> HCL patterns:
                  </span>
                  {active.patterns.map((p) => (
                    <span
                      key={p}
                      className="rounded border border-indigo-200 bg-indigo-50 px-2 py-0.5 font-mono text-[11px] font-medium text-indigo-700 dark:border-indigo-800 dark:bg-indigo-950/60 dark:text-indigo-300"
                    >
                      {p}
                    </span>
                  ))}
                </div>
              )}

              {/* Clickable Evidence Links */}
              {active.linkedEvidence.length > 0 && (
                <div className="mt-4 border-t border-slate-100 pt-3 dark:border-slate-800">
                  <div className="mb-2 inline-flex items-center gap-1.5 text-[11px] font-semibold uppercase tracking-wide text-slate-500 dark:text-slate-400">
                    <Link2 className="h-3.5 w-3.5" /> Linked Evidence & Diagrams
                  </div>
                  <div className="flex flex-wrap gap-2">
                    {active.linkedEvidence.map((link) => (
                      <button
                        key={link.path}
                        onClick={() => onOpenFile(link.path)}
                        className="inline-flex items-center gap-1 rounded-lg border border-slate-200 bg-slate-50 px-2.5 py-1 text-xs font-medium text-slate-700 hover:border-blue-400 hover:text-blue-700 cursor-pointer dark:border-slate-700 dark:bg-slate-800/80 dark:text-slate-200 dark:hover:border-blue-500 dark:hover:text-blue-300"
                      >
                        {link.label}
                        <ArrowUpRight className="h-3 w-3 opacity-70" />
                      </button>
                    ))}
                  </div>
                </div>
              )}
            </div>

            {active.status === 'planned' ? (
              <div className="rounded-xl border border-dashed border-slate-300 bg-white p-8 text-center dark:border-slate-700 dark:bg-slate-900">
                <Clock className="mx-auto h-7 w-7 text-slate-400 mb-2" />
                <div className="text-sm font-semibold text-slate-800 dark:text-slate-200">
                  Planned Scaffold — No Populated HCL Yet
                </div>
                <p className="mt-1 text-xs text-slate-500 max-w-md mx-auto dark:text-slate-400">
                  This folder exists in the repository with empty placeholder `.tf` files prepared for Track 3 / multi-stage rollout.
                </p>
              </div>
            ) : (
              <div className="rounded-xl border border-slate-200 bg-white shadow-xs overflow-hidden dark:border-slate-800 dark:bg-slate-900">
                {/* Detail sub-tabs */}
                <div className="flex flex-wrap gap-1 border-b border-slate-200 bg-slate-50 px-3 py-2 dark:border-slate-800 dark:bg-slate-900/70">
                  {(
                    [
                      { id: 'resources', label: `Resources (${active.resources.length})` },
                      { id: 'variables', label: `Variables (${active.variables.length})` },
                      { id: 'outputs', label: `Outputs (${active.outputs.length})` },
                      { id: 'data', label: `Data & Modules (${active.dataSources.length + active.moduleCalls.length})` },
                      { id: 'files', label: `Files (${active.files.length})` },
                    ] as Array<{ id: DetailTab; label: string }>
                  ).map((t) => (
                    <button
                      key={t.id}
                      onClick={() => setDetailTab(t.id)}
                      className={`rounded-md px-3 py-1.5 text-xs font-medium cursor-pointer transition ${
                        detailTab === t.id
                          ? 'bg-white text-slate-900 shadow-xs border border-slate-200 dark:bg-slate-800 dark:text-white dark:border-slate-700'
                          : 'text-slate-600 hover:text-slate-900 dark:text-slate-400 dark:hover:text-slate-200'
                      }`}
                    >
                      {t.label}
                    </button>
                  ))}
                </div>

                {detailTab === 'resources' && (
                  <div className="overflow-x-auto">
                    {active.resources.length === 0 ? (
                      <div className="p-6 text-xs text-slate-500 dark:text-slate-400">
                        No direct `resource` blocks — check the Data & Modules tab for module calls.
                      </div>
                    ) : (
                      <table className="min-w-full divide-y divide-slate-200 text-xs dark:divide-slate-800">
                        <thead className="bg-slate-50/70 dark:bg-slate-900">
                          <tr>
                            <th className="px-4 py-2.5 text-left font-semibold text-slate-700 dark:text-slate-300">Address</th>
                            <th className="px-4 py-2.5 text-left font-semibold text-slate-700 dark:text-slate-300">Meta / Functions</th>
                            <th className="px-4 py-2.5 text-left font-semibold text-slate-700 dark:text-slate-300">Source</th>
                          </tr>
                        </thead>
                        <tbody className="divide-y divide-slate-100 dark:divide-slate-800">
                          {active.resources.map((r) => (
                            <tr key={`${r.file}:${r.line}`} className="hover:bg-slate-50/80 dark:hover:bg-slate-800/50">
                              <td className="px-4 py-2.5 font-mono">
                                <span className="text-indigo-700 dark:text-indigo-300 font-semibold">{r.type}</span>
                                <span className="text-slate-400">.</span>
                                <span className="text-slate-900 dark:text-slate-100">{r.name}</span>
                              </td>
                              <td className="px-4 py-2.5">
                                <div className="flex flex-wrap gap-1">
                                  {r.meta.map((m) => (
                                    <span
                                      key={m}
                                      className="rounded bg-slate-100 px-1.5 py-0.5 font-mono text-[10px] text-slate-600 dark:bg-slate-800 dark:text-slate-300"
                                    >
                                      {m}
                                    </span>
                                  ))}
                                </div>
                              </td>
                              <td className="px-4 py-2.5 font-mono text-[11px]">
                                <button
                                  onClick={() => onOpenFile(r.file, r.line)}
                                  className="inline-flex items-center gap-1 text-blue-700 hover:underline cursor-pointer dark:text-blue-400"
                                >
                                  {r.file.split('/').pop()}:{r.line}
                                  <ArrowUpRight className="h-3 w-3" />
                                </button>
                              </td>
                            </tr>
                          ))}
                        </tbody>
                      </table>
                    )}
                  </div>
                )}

                {detailTab === 'variables' && (
                  <div className="overflow-x-auto">
                    {active.variables.length === 0 ? (
                      <div className="p-6 text-xs text-slate-500 dark:text-slate-400">No input variables declared.</div>
                    ) : (
                      <table className="min-w-full divide-y divide-slate-200 text-xs dark:divide-slate-800">
                        <thead className="bg-slate-50/70 dark:bg-slate-900">
                          <tr>
                            <th className="px-4 py-2.5 text-left font-semibold text-slate-700 dark:text-slate-300">Name</th>
                            <th className="px-4 py-2.5 text-left font-semibold text-slate-700 dark:text-slate-300">Type</th>
                            <th className="px-4 py-2.5 text-left font-semibold text-slate-700 dark:text-slate-300">Default</th>
                            <th className="px-4 py-2.5 text-left font-semibold text-slate-700 dark:text-slate-300">Source</th>
                          </tr>
                        </thead>
                        <tbody className="divide-y divide-slate-100 dark:divide-slate-800">
                          {active.variables.map((v) => (
                            <tr key={`${v.file}:${v.line}`} className="hover:bg-slate-50/80 dark:hover:bg-slate-800/50">
                              <td className="px-4 py-2.5">
                                <div className="font-mono font-semibold text-slate-900 dark:text-white">{v.name}</div>
                                {v.description && (
                                  <div className="text-[11px] text-slate-500 dark:text-slate-400 mt-0.5">{v.description}</div>
                                )}
                              </td>
                              <td className="px-4 py-2.5 font-mono text-[11px] text-sky-700 dark:text-sky-300">{v.type}</td>
                              <td className="px-4 py-2.5 font-mono text-[11px] text-slate-600 dark:text-slate-300 max-w-[180px] truncate">{v.defaultValue}</td>
                              <td className="px-4 py-2.5 font-mono text-[11px]">
                                <button
                                  onClick={() => onOpenFile(v.file, v.line)}
                                  className="inline-flex items-center gap-1 text-blue-700 hover:underline cursor-pointer dark:text-blue-400"
                                >
                                  {v.file.split('/').pop()}:{v.line}
                                  <ArrowUpRight className="h-3 w-3" />
                                </button>
                              </td>
                            </tr>
                          ))}
                        </tbody>
                      </table>
                    )}
                  </div>
                )}

                {detailTab === 'outputs' && (
                  <div className="overflow-x-auto">
                    {active.outputs.length === 0 ? (
                      <div className="p-6 text-xs text-slate-500 dark:text-slate-400">No outputs declared.</div>
                    ) : (
                      <table className="min-w-full divide-y divide-slate-200 text-xs dark:divide-slate-800">
                        <thead className="bg-slate-50/70 dark:bg-slate-900">
                          <tr>
                            <th className="px-4 py-2.5 text-left font-semibold text-slate-700 dark:text-slate-300">Output</th>
                            <th className="px-4 py-2.5 text-left font-semibold text-slate-700 dark:text-slate-300">Value Expression</th>
                            <th className="px-4 py-2.5 text-left font-semibold text-slate-700 dark:text-slate-300">Source</th>
                          </tr>
                        </thead>
                        <tbody className="divide-y divide-slate-100 dark:divide-slate-800">
                          {active.outputs.map((o) => (
                            <tr key={`${o.file}:${o.line}`} className="hover:bg-slate-50/80 dark:hover:bg-slate-800/50">
                              <td className="px-4 py-2.5 font-mono font-semibold text-emerald-700 dark:text-emerald-300">{o.name}</td>
                              <td className="px-4 py-2.5 font-mono text-[11px] text-slate-600 dark:text-slate-300">{o.value || '—'}</td>
                              <td className="px-4 py-2.5 font-mono text-[11px]">
                                <button
                                  onClick={() => onOpenFile(o.file, o.line)}
                                  className="inline-flex items-center gap-1 text-blue-700 hover:underline cursor-pointer dark:text-blue-400"
                                >
                                  {o.file.split('/').pop()}:{o.line}
                                  <ArrowUpRight className="h-3 w-3" />
                                </button>
                              </td>
                            </tr>
                          ))}
                        </tbody>
                      </table>
                    )}
                  </div>
                )}

                {detailTab === 'data' && (
                  <div className="divide-y divide-slate-100 dark:divide-slate-800">
                    {active.moduleCalls.map((m) => (
                      <div key={`${m.file}:${m.line}`} className="flex items-center justify-between gap-3 px-4 py-3 text-xs">
                        <div>
                          <div className="inline-flex items-center gap-1.5 font-mono font-semibold text-slate-900 dark:text-white">
                            <GitBranch className="h-3.5 w-3.5 text-violet-500" />
                            module.{m.name}
                          </div>
                          <div className="font-mono text-[11px] text-slate-500 dark:text-slate-400 mt-0.5">
                            source = "{m.source}"
                          </div>
                        </div>
                        <button
                          onClick={() => onOpenFile(m.file, m.line)}
                          className="inline-flex items-center gap-1 font-mono text-[11px] text-blue-700 hover:underline cursor-pointer dark:text-blue-400"
                        >
                          {m.file.split('/').pop()}:{m.line}
                          <ArrowUpRight className="h-3 w-3" />
                        </button>
                      </div>
                    ))}
                    {active.dataSources.map((d) => (
                      <div key={`${d.file}:${d.line}`} className="flex items-center justify-between gap-3 px-4 py-3 text-xs">
                        <div className="font-mono">
                          <span className="text-amber-700 dark:text-amber-300 font-semibold">data.{d.type}</span>
                          <span className="text-slate-400">.</span>
                          <span className="text-slate-900 dark:text-slate-100">{d.name}</span>
                        </div>
                        <button
                          onClick={() => onOpenFile(d.file, d.line)}
                          className="inline-flex items-center gap-1 font-mono text-[11px] text-blue-700 hover:underline cursor-pointer dark:text-blue-400"
                        >
                          {d.file.split('/').pop()}:{d.line}
                          <ArrowUpRight className="h-3 w-3" />
                        </button>
                      </div>
                    ))}
                    {active.dataSources.length === 0 && active.moduleCalls.length === 0 && (
                      <div className="p-6 text-xs text-slate-500 dark:text-slate-400">
                        No `data` sources or `module` calls in this unit.
                      </div>
                    )}
                  </div>
                )}

                {detailTab === 'files' && (
                  <div className="divide-y divide-slate-100 dark:divide-slate-800">
                    {active.files.map((f) => (
                      <button
                        key={f.path}
                        onClick={() => onOpenFile(f.path)}
                        className="flex w-full items-center justify-between gap-3 px-4 py-2.5 text-left text-xs hover:bg-slate-50 cursor-pointer dark:hover:bg-slate-800/60"
                      >
                        <span className="inline-flex items-center gap-2 font-mono text-slate-800 dark:text-slate-200">
                          <FileCode2 className="h-3.5 w-3.5 text-slate-400" />
                          {f.name}
                        </span>
                        <span className="font-mono text-[11px] text-slate-500 dark:text-slate-400">
                          {f.size === 0 ? 'empty' : `${f.size} B`}
                        </span>
                      </button>
                    ))}
                  </div>
                )}
              </div>
            )}
          </div>
        )}
      </div>
    </div>
  );
}
