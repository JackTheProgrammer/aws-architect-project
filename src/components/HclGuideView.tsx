import { useState } from 'react';
import { ArrowUpRight, GraduationCap, Lightbulb } from 'lucide-react';
import { CodeViewer } from './CodeViewer';
import type { HclConcept } from '../types';

interface HclGuideViewProps {
  concepts: HclConcept[];
  onOpenFile: (path: string, line?: number) => void;
}

export function HclGuideView({ concepts, onOpenFile }: HclGuideViewProps) {
  const categories = Array.from(new Set(concepts.map((c) => c.category)));
  const [selectedId, setSelectedId] = useState(concepts[0]?.id || '');
  const active = concepts.find((c) => c.id === selectedId) || concepts[0];

  return (
    <div className="space-y-5">
      <div>
        <h1 className="text-xl font-bold tracking-tight text-slate-900 dark:text-white">
          Terraform HCL Concept Guide
        </h1>
        <p className="text-sm text-slate-500 dark:text-slate-400">
          Every core HCL concept illustrated with real, live code excerpts from your Rahbar Logistics `.tf` files.
        </p>
      </div>

      <div className="grid grid-cols-1 gap-5 lg:grid-cols-[300px_1fr]">
        {/* Concept Nav */}
        <div className="rounded-xl border border-slate-200 bg-white shadow-xs overflow-hidden self-start dark:border-slate-800 dark:bg-slate-900">
          {categories.map((cat) => (
            <div key={cat}>
              <div className="border-y border-slate-200 bg-slate-50 px-4 py-2 text-[10px] font-semibold uppercase tracking-wider text-slate-500 first:border-t-0 dark:border-slate-800 dark:bg-slate-950/60 dark:text-slate-400">
                {cat}
              </div>
              <div className="divide-y divide-slate-100 dark:divide-slate-800">
                {concepts
                  .filter((c) => c.category === cat)
                  .map((c) => {
                    const isSelected = active?.id === c.id;
                    return (
                      <button
                        key={c.id}
                        onClick={() => setSelectedId(c.id)}
                        className={`flex w-full items-center justify-between gap-2 px-4 py-2.5 text-left transition cursor-pointer ${
                          isSelected
                            ? 'bg-blue-50/80 border-l-2 border-l-blue-600 dark:bg-blue-950/50 dark:border-l-blue-400'
                            : 'hover:bg-slate-50 dark:hover:bg-slate-800/50'
                        }`}
                      >
                        <span className="text-xs font-medium text-slate-900 dark:text-slate-100 truncate">
                          {c.title}
                        </span>
                        <span className="rounded-full bg-slate-100 px-2 py-0.5 font-mono text-[10px] text-slate-600 shrink-0 dark:bg-slate-800 dark:text-slate-300">
                          {c.occurrences}
                        </span>
                      </button>
                    );
                  })}
              </div>
            </div>
          ))}
        </div>

        {/* Concept Content */}
        {active && (
          <div className="space-y-4">
            <div className="rounded-xl border border-slate-200 bg-white p-6 shadow-xs dark:border-slate-800 dark:bg-slate-900">
              <div className="flex flex-wrap items-center justify-between gap-2">
                <span className="inline-flex items-center gap-1.5 rounded-full bg-indigo-50 border border-indigo-200 px-2.5 py-0.5 text-[11px] font-semibold text-indigo-700 dark:bg-indigo-950/60 dark:border-indigo-800 dark:text-indigo-300">
                  <GraduationCap className="h-3.5 w-3.5" />
                  {active.category}
                </span>
                <span className="font-mono text-xs text-slate-500 dark:text-slate-400">
                  {active.occurrences} occurrences in repo
                </span>
              </div>

              <h2 className="mt-3 text-xl font-bold text-slate-900 dark:text-white">
                {active.title}
              </h2>
              <div className="mt-2 inline-block rounded-lg border border-slate-200 bg-slate-950 px-3 py-1.5 font-mono text-xs text-sky-300 dark:border-slate-700">
                {active.keyword}
              </div>

              <p className="mt-4 text-sm leading-relaxed text-slate-700 dark:text-slate-300">
                {active.summary}
              </p>

              <div className="mt-4 flex items-start gap-2.5 rounded-lg border border-amber-200 bg-amber-50/80 p-3.5 text-xs text-amber-900 dark:border-amber-800/80 dark:bg-amber-950/40 dark:text-amber-200">
                <Lightbulb className="h-4 w-4 text-amber-600 dark:text-amber-400 shrink-0 mt-0.5" />
                <div>
                  <span className="font-semibold">Key takeaway:</span> {active.takeaway}
                </div>
              </div>
            </div>

            <div className="space-y-4">
              {active.examples.length === 0 ? (
                <div className="rounded-xl border border-dashed border-slate-300 bg-white p-6 text-xs text-slate-500 dark:border-slate-700 dark:bg-slate-900 dark:text-slate-400">
                  Not yet used in the populated `.tf` files — great candidate for Track 3 compute modules.
                </div>
              ) : (
                active.examples.map((ex, i) => (
                  <div
                    key={`${ex.file}:${ex.line}:${i}`}
                    className="rounded-xl border border-slate-200 bg-white shadow-xs overflow-hidden dark:border-slate-800 dark:bg-slate-900"
                  >
                    <div className="flex items-center justify-between gap-2 border-b border-slate-200 bg-slate-50 px-4 py-2.5 dark:border-slate-800 dark:bg-slate-900/80">
                      <span className="font-mono text-xs text-slate-700 dark:text-slate-300 truncate">
                        {ex.file} <span className="text-slate-400">· line {ex.line}</span>
                      </span>
                      <button
                        onClick={() => onOpenFile(ex.file, ex.line)}
                        className="inline-flex items-center gap-1 rounded-md border border-slate-200 bg-white px-2.5 py-1 text-[11px] font-medium text-blue-700 hover:bg-blue-50 cursor-pointer shrink-0 dark:border-slate-700 dark:bg-slate-800 dark:text-blue-400 dark:hover:bg-slate-700"
                      >
                        Open in Explorer
                        <ArrowUpRight className="h-3 w-3" />
                      </button>
                    </div>
                    <CodeViewer
                      code={ex.snippet}
                      filePath={ex.file}
                      startLine={ex.line}
                      compact
                    />
                  </div>
                ))
              )}
            </div>
          </div>
        )}
      </div>
    </div>
  );
}
