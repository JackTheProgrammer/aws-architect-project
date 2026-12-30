import { useEffect, useMemo, useState } from 'react';
import { ArrowUpRight, Check, Copy, FileCode2, FolderOpen, Link2, Search } from 'lucide-react';
import { CodeViewer } from './CodeViewer';
import { getRelatedLinks } from '../utils/evidenceLinks';
import type { RepoFileEntry } from '../types';

interface ExplorerViewProps {
  files: RepoFileEntry[];
  initialPath?: string;
  initialLine?: number;
}

function formatBytes(bytes: number): string {
  if (bytes === 0) return '0 B';
  if (bytes < 1024) return `${bytes} B`;
  return `${(bytes / 1024).toFixed(1)} KB`;
}

export function ExplorerView({ files, initialPath, initialLine }: ExplorerViewProps) {
  const [category, setCategory] = useState<string>('ALL');
  const [search, setSearch] = useState('');
  const [hideEmpty, setHideEmpty] = useState(true);
  const [selectedPath, setSelectedPath] = useState<string>(
    initialPath || 'modules/networking/main.tf',
  );
  const [highlightLine, setHighlightLine] = useState<number | undefined>(initialLine);
  const [content, setContent] = useState<string>('');
  const [loading, setLoading] = useState(false);
  const [copied, setCopied] = useState(false);

  useEffect(() => {
    if (initialPath) {
      setSelectedPath(initialPath);
      setHighlightLine(initialLine);
    }
  }, [initialPath, initialLine]);

  useEffect(() => {
    if (!selectedPath) return;
    let cancelled = false;
    setLoading(true);
    fetch(`/api/file?path=${encodeURIComponent(selectedPath)}`)
      .then((res) => res.json())
      .then((data) => {
        if (!cancelled) {
          setContent(typeof data.content === 'string' ? data.content : data.error || '');
        }
      })
      .catch(() => {
        if (!cancelled) setContent('Failed to load file content.');
      })
      .finally(() => {
        if (!cancelled) setLoading(false);
      });
    return () => {
      cancelled = true;
    };
  }, [selectedPath]);

  const categories = useMemo(
    () => ['ALL', ...Array.from(new Set(files.map((f) => f.category))).sort()],
    [files],
  );

  const filteredFiles = useMemo(() => {
    const q = search.trim().toLowerCase();
    return files.filter((f) => {
      if (hideEmpty && f.empty) return false;
      if (category !== 'ALL' && f.category !== category) return false;
      if (q && !f.path.toLowerCase().includes(q)) return false;
      return true;
    });
  }, [files, hideEmpty, category, search]);

  const relatedLinks = useMemo(() => getRelatedLinks(selectedPath), [selectedPath]);

  const handleSelectFile = (path: string) => {
    setSelectedPath(path);
    setHighlightLine(undefined);
  };

  const handleCopy = async () => {
    await navigator.clipboard.writeText(content);
    setCopied(true);
    setTimeout(() => setCopied(false), 1500);
  };

  return (
    <div className="space-y-4">
      <div>
        <h1 className="text-xl font-bold tracking-tight text-slate-900 dark:text-white">
          Terraform & Artifact Explorer
        </h1>
        <p className="text-sm text-slate-500 dark:text-slate-400">
          Syntax-highlighted HCL, JSON, shell, and diff viewer with clickable links to matching AWS verification evidence.
        </p>
      </div>

      <div className="grid grid-cols-1 gap-4 lg:grid-cols-[340px_1fr]">
        {/* File Tree Pane */}
        <div className="rounded-xl border border-slate-200 bg-white shadow-xs overflow-hidden flex flex-col max-h-[720px] dark:border-slate-800 dark:bg-slate-900">
          <div className="border-b border-slate-200 bg-slate-50 p-3 space-y-2.5 dark:border-slate-800 dark:bg-slate-900/80">
            <div className="relative">
              <Search className="absolute left-2.5 top-2 h-3.5 w-3.5 text-slate-400" />
              <input
                type="text"
                value={search}
                onChange={(e) => setSearch(e.target.value)}
                placeholder="Search paths (.tf, .json, .sh)..."
                className="w-full rounded-lg border border-slate-200 bg-white py-1.5 pl-8 pr-3 text-xs text-slate-900 focus:border-blue-500 focus:outline-none dark:border-slate-700 dark:bg-slate-950 dark:text-slate-100"
              />
            </div>
            <div className="flex items-center justify-between gap-2">
              <select
                value={category}
                onChange={(e) => setCategory(e.target.value)}
                className="flex-1 rounded-lg border border-slate-200 bg-white px-2.5 py-1 text-xs text-slate-700 dark:border-slate-700 dark:bg-slate-950 dark:text-slate-200"
              >
                {categories.map((c) => (
                  <option key={c} value={c}>{c === 'ALL' ? 'All Folders' : c}/</option>
                ))}
              </select>
              <label className="inline-flex items-center gap-1.5 text-[11px] text-slate-600 cursor-pointer shrink-0 dark:text-slate-400">
                <input
                  type="checkbox"
                  checked={hideEmpty}
                  onChange={(e) => setHideEmpty(e.target.checked)}
                  className="rounded border-slate-300"
                />
                Hide empty
              </label>
            </div>
            <div className="text-[11px] text-slate-500 font-mono dark:text-slate-400">
              {filteredFiles.length} files shown
            </div>
          </div>
          <div className="divide-y divide-slate-100 overflow-y-auto flex-1 dark:divide-slate-800">
            {filteredFiles.map((f) => (
              <button
                key={f.path}
                onClick={() => handleSelectFile(f.path)}
                className={`w-full px-3.5 py-2 text-left transition cursor-pointer ${
                  selectedPath === f.path
                    ? 'bg-blue-50 border-l-2 border-l-blue-600 dark:bg-blue-950/50 dark:border-l-blue-400'
                    : 'hover:bg-slate-50 dark:hover:bg-slate-800/50'
                }`}
              >
                <div className="flex items-center justify-between gap-2">
                  <span className="inline-flex items-center gap-1.5 min-w-0">
                    <FileCode2 className={`h-3.5 w-3.5 shrink-0 ${f.empty ? 'text-slate-300 dark:text-slate-600' : 'text-slate-500 dark:text-slate-400'}`} />
                    <span className={`font-mono text-[11px] truncate ${f.empty ? 'text-slate-400 dark:text-slate-500' : 'text-slate-800 dark:text-slate-200'}`}>
                      {f.path}
                    </span>
                  </span>
                  <span className="font-mono text-[10px] text-slate-400 shrink-0">
                    {formatBytes(f.size)}
                  </span>
                </div>
              </button>
            ))}
          </div>
        </div>

        {/* Code Viewer Pane */}
        <div className="rounded-xl border border-slate-200 bg-white shadow-xs overflow-hidden flex flex-col max-h-[720px] dark:border-slate-800 dark:bg-slate-900">
          <div className="flex items-center justify-between gap-2 border-b border-slate-200 bg-slate-50 px-4 py-2.5 dark:border-slate-800 dark:bg-slate-900/80">
            <div className="flex items-center gap-2 min-w-0">
              <FolderOpen className="h-4 w-4 text-slate-400 shrink-0" />
              <span className="font-mono text-xs font-medium text-slate-900 dark:text-white truncate">
                {selectedPath}
                {highlightLine ? (
                  <span className="ml-2 rounded bg-blue-100 px-1.5 py-0.5 text-[10px] text-blue-700 dark:bg-blue-950 dark:text-blue-300">
                    line {highlightLine}
                  </span>
                ) : null}
              </span>
            </div>
            <button
              onClick={() => void handleCopy()}
              className="inline-flex items-center gap-1.5 rounded-lg border border-slate-200 bg-white px-2.5 py-1 text-xs font-medium text-slate-700 hover:bg-slate-50 shrink-0 cursor-pointer dark:border-slate-700 dark:bg-slate-800 dark:text-slate-200 dark:hover:bg-slate-700"
            >
              {copied ? <Check className="h-3.5 w-3.5 text-emerald-600" /> : <Copy className="h-3.5 w-3.5" />}
              {copied ? 'Copied' : 'Copy'}
            </button>
          </div>

          {/* Clickable Related Evidence / Terraform Cross-Links */}
          {relatedLinks.length > 0 && (
            <div className="flex flex-wrap items-center gap-1.5 border-b border-slate-200 bg-blue-50/50 px-4 py-2 dark:border-slate-800 dark:bg-blue-950/25">
              <span className="inline-flex items-center gap-1 text-[10px] font-semibold uppercase tracking-wide text-slate-500 mr-1 dark:text-slate-400">
                <Link2 className="h-3 w-3" /> Related:
              </span>
              {relatedLinks.map((link) => (
                <button
                  key={link.path}
                  onClick={() => handleSelectFile(link.path)}
                  className="inline-flex items-center gap-1 rounded border border-slate-200 bg-white px-2 py-0.5 text-[11px] font-medium text-slate-700 hover:border-blue-400 hover:text-blue-700 cursor-pointer dark:border-slate-700 dark:bg-slate-900 dark:text-slate-200 dark:hover:border-blue-500 dark:hover:text-blue-300"
                >
                  {link.label}
                  <ArrowUpRight className="h-2.5 w-2.5 opacity-70" />
                </button>
              ))}
            </div>
          )}

          <div className="flex-1 overflow-auto bg-slate-950">
            {loading ? (
              <div className="p-4 text-xs text-slate-400 font-mono">Loading file...</div>
            ) : content ? (
              <CodeViewer
                code={content}
                filePath={selectedPath}
                highlightLine={highlightLine}
              />
            ) : (
              <div className="p-6 text-xs text-slate-400 italic">
                This repository file is an empty placeholder (0 bytes). Check the Roadmap tab for planned Track 3 work.
              </div>
            )}
          </div>
        </div>
      </div>
    </div>
  );
}
