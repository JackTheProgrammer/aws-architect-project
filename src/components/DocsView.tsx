import { useState } from 'react';
import { BookOpen } from 'lucide-react';
import { MarkdownView } from './MarkdownView';
import type { DocItem } from '../types';

export function DocsView({ docs }: { docs: DocItem[] }) {
  const [selectedId, setSelectedId] = useState(docs[0]?.id || '');
  const active = docs.find((d) => d.id === selectedId) || docs[0];

  const categories = Array.from(new Set(docs.map((d) => d.category)));

  return (
    <div className="space-y-4">
      <div>
        <h1 className="text-xl font-bold tracking-tight text-slate-900 dark:text-white">
          Design Docs & Architecture Q&A
        </h1>
        <p className="text-sm text-slate-500 dark:text-slate-400">
          Populated Markdown design decisions, deviation records, and Track 1 / Track 2 interview-ready Q&A.
        </p>
      </div>

      <div className="grid grid-cols-1 gap-5 lg:grid-cols-[290px_1fr]">
        <div className="rounded-xl border border-slate-200 bg-white shadow-xs overflow-hidden self-start dark:border-slate-800 dark:bg-slate-900">
          {categories.map((cat) => (
            <div key={cat}>
              <div className="bg-slate-50 px-4 py-2 text-[11px] font-semibold uppercase tracking-wide text-slate-500 border-y border-slate-200 first:border-t-0 dark:bg-slate-950/60 dark:text-slate-400 dark:border-slate-800">
                {cat}
              </div>
              <div className="divide-y divide-slate-100 dark:divide-slate-800">
                {docs
                  .filter((d) => d.category === cat)
                  .map((d) => (
                    <button
                      key={d.id}
                      onClick={() => setSelectedId(d.id)}
                      className={`w-full px-4 py-2.5 text-left transition cursor-pointer ${
                        active?.id === d.id
                          ? 'bg-blue-50 border-l-2 border-l-blue-600 dark:bg-blue-950/50 dark:border-l-blue-400'
                          : 'hover:bg-slate-50 dark:hover:bg-slate-800/50'
                      }`}
                    >
                      <div className="text-xs font-medium text-slate-900 dark:text-slate-100">{d.title}</div>
                      <div className="font-mono text-[10px] text-slate-400 truncate mt-0.5">{d.path}</div>
                    </button>
                  ))}
              </div>
            </div>
          ))}
        </div>

        {active && (
          <div className="rounded-xl border border-slate-200 bg-white shadow-xs overflow-hidden dark:border-slate-800 dark:bg-slate-900">
            <div className="flex items-center gap-2 border-b border-slate-200 bg-slate-50 px-6 py-3 dark:border-slate-800 dark:bg-slate-900/80">
              <BookOpen className="h-4 w-4 text-blue-600 dark:text-blue-400" />
              <span className="font-mono text-xs text-slate-600 dark:text-slate-300">{active.path}</span>
            </div>
            <div className="p-6 max-w-4xl">
              <MarkdownView content={active.content} />
            </div>
          </div>
        )}
      </div>
    </div>
  );
}
