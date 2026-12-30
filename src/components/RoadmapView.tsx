import { AlertTriangle, CheckCircle2, Clock, FileCode2, Map } from 'lucide-react';
import type { RoadmapGroup } from '../types';

interface RoadmapViewProps {
  groups: RoadmapGroup[];
  onOpenFile: (path: string) => void;
}

export function RoadmapView({ groups, onOpenFile }: RoadmapViewProps) {
  const statusBadge = (status: RoadmapGroup['status']) => {
    if (status === 'complete') {
      return (
        <span className="inline-flex items-center gap-1 rounded-full bg-emerald-50 px-2.5 py-0.5 text-[11px] font-semibold text-emerald-700 border border-emerald-200 dark:bg-emerald-950/60 dark:text-emerald-300 dark:border-emerald-800">
          <CheckCircle2 className="h-3 w-3" /> Complete
        </span>
      );
    }
    if (status === 'partial') {
      return (
        <span className="inline-flex items-center gap-1 rounded-full bg-amber-50 px-2.5 py-0.5 text-[11px] font-semibold text-amber-800 border border-amber-200 dark:bg-amber-950/60 dark:text-amber-300 dark:border-amber-800">
          <AlertTriangle className="h-3 w-3" /> Deviations Noted
        </span>
      );
    }
    return (
      <span className="inline-flex items-center gap-1 rounded-full bg-slate-100 px-2.5 py-0.5 text-[11px] font-semibold text-slate-600 border border-slate-200 dark:bg-slate-800 dark:text-slate-300 dark:border-slate-700">
        <Clock className="h-3 w-3" /> Planned
      </span>
    );
  };

  const totalItems = groups.reduce((s, g) => s + g.items.length, 0);
  const doneItems = groups.reduce(
    (s, g) => s + g.items.filter((i) => i.status === 'populated').length,
    0,
  );
  const pct = totalItems > 0 ? Math.round((doneItems / totalItems) * 100) : 0;

  return (
    <div className="space-y-6">
      <div className="flex flex-col gap-3 sm:flex-row sm:items-center sm:justify-between">
        <div>
          <h1 className="text-xl font-bold tracking-tight text-slate-900 dark:text-white flex items-center gap-2">
            <Map className="h-5 w-5 text-blue-600 dark:text-blue-400" />
            Architecture & Track 3 Roadmap
          </h1>
          <p className="text-sm text-slate-500 dark:text-slate-400">
            Clear view of completed Track 1/2 Terraform modules alongside scaffolded placeholders reserved for Track 3 compute, multi-stage environments, and diagrams.
          </p>
        </div>
        <div className="rounded-xl border border-slate-200 bg-white px-4 py-2.5 shadow-xs shrink-0 dark:border-slate-800 dark:bg-slate-900">
          <div className="text-[11px] text-slate-500 dark:text-slate-400">Core Scaffold Completion</div>
          <div className="mt-1 flex items-center gap-3">
            <span className="font-mono text-lg font-bold text-slate-900 dark:text-white">{pct}%</span>
            <span className="font-mono text-xs text-slate-500 dark:text-slate-400">
              {doneItems}/{totalItems} files
            </span>
          </div>
          <div className="mt-1.5 h-1.5 w-40 rounded-full bg-slate-100 overflow-hidden dark:bg-slate-800">
            <div className="h-full rounded-full bg-blue-600 dark:bg-blue-500" style={{ width: `${pct}%` }} />
          </div>
        </div>
      </div>

      <div className="space-y-4">
        {groups.map((g) => {
          const populated = g.items.filter((i) => i.status === 'populated').length;
          return (
            <div
              key={g.id}
              className="rounded-xl border border-slate-200 bg-white shadow-xs overflow-hidden dark:border-slate-800 dark:bg-slate-900"
            >
              <div className="flex flex-wrap items-start justify-between gap-3 border-b border-slate-200 bg-slate-50/70 px-5 py-4 dark:border-slate-800 dark:bg-slate-950/40">
                <div>
                  <div className="text-[11px] font-semibold uppercase tracking-wide text-slate-500 dark:text-slate-400">
                    {g.track} · {populated}/{g.items.length} populated
                  </div>
                  <h2 className="mt-0.5 text-sm font-bold text-slate-900 dark:text-white">{g.title}</h2>
                  <p className="mt-1 text-xs text-slate-600 max-w-2xl dark:text-slate-400">
                    {g.description}
                  </p>
                </div>
                {statusBadge(g.status)}
              </div>
              <div className="grid grid-cols-1 gap-2 p-4 sm:grid-cols-2 lg:grid-cols-3">
                {g.items.map((item) => (
                  <button
                    key={item.path}
                    onClick={() => onOpenFile(item.path)}
                    className={`flex items-center justify-between gap-2 rounded-lg border px-3 py-2 text-left text-xs transition cursor-pointer ${
                      item.status === 'populated'
                        ? 'border-emerald-200 bg-emerald-50/50 hover:bg-emerald-50 text-emerald-950 dark:border-emerald-900 dark:bg-emerald-950/30 dark:text-emerald-200'
                        : 'border-dashed border-slate-200 bg-slate-50/60 hover:bg-slate-100 text-slate-600 dark:border-slate-700 dark:bg-slate-800/40 dark:text-slate-400'
                    }`}
                  >
                    <span className="inline-flex items-center gap-1.5 min-w-0">
                      <FileCode2 className={`h-3.5 w-3.5 shrink-0 ${item.status === 'populated' ? 'text-emerald-600 dark:text-emerald-400' : 'text-slate-400'}`} />
                      <span className="font-mono text-[11px] truncate">{item.path}</span>
                    </span>
                    <span className="font-mono text-[10px] opacity-75 shrink-0">
                      {item.status === 'populated' ? `${(item.size / 1024).toFixed(1)}K` : '0 B'}
                    </span>
                  </button>
                ))}
              </div>
            </div>
          );
        })}
      </div>
    </div>
  );
}
