import { useRef, useState } from 'react';
import {
  Check,
  Code2,
  Copy,
  Eye,
  Move,
  RotateCcw,
  ZoomIn,
  ZoomOut,
} from 'lucide-react';
import { MermaidDiagram } from './MermaidDiagram';
import { CodeViewer } from './CodeViewer';
import type { DiagramItem } from '../types';

interface DiagramsViewProps {
  diagrams: DiagramItem[];
  theme: 'light' | 'dark';
}

export function DiagramsView({ diagrams, theme }: DiagramsViewProps) {
  const [trackFilter, setTrackFilter] = useState<'all' | 'track-1' | 'track-2'>('all');
  const [selectedId, setSelectedId] = useState<string>(diagrams[0]?.id || '');
  const [showSource, setShowSource] = useState(false);
  const [copied, setCopied] = useState(false);
  const [zoom, setZoom] = useState(1);
  const [pan, setPan] = useState({ x: 0, y: 0 });
  const dragRef = useRef<{ active: boolean; startX: number; startY: number; origX: number; origY: number }>({
    active: false,
    startX: 0,
    startY: 0,
    origX: 0,
    origY: 0,
  });

  const filtered = diagrams.filter((d) => trackFilter === 'all' || d.track === trackFilter);
  const active = filtered.find((d) => d.id === selectedId) || filtered[0];

  const resetView = () => {
    setZoom(1);
    setPan({ x: 0, y: 0 });
  };

  const handleCopy = async () => {
    if (!active) return;
    await navigator.clipboard.writeText(active.code);
    setCopied(true);
    setTimeout(() => setCopied(false), 1500);
  };

  const handlePointerDown = (e: React.PointerEvent<HTMLDivElement>) => {
    if (showSource) return;
    dragRef.current = {
      active: true,
      startX: e.clientX,
      startY: e.clientY,
      origX: pan.x,
      origY: pan.y,
    };
    e.currentTarget.setPointerCapture(e.pointerId);
  };

  const handlePointerMove = (e: React.PointerEvent<HTMLDivElement>) => {
    if (!dragRef.current.active) return;
    setPan({
      x: dragRef.current.origX + (e.clientX - dragRef.current.startX),
      y: dragRef.current.origY + (e.clientY - dragRef.current.startY),
    });
  };

  const handlePointerUp = () => {
    dragRef.current.active = false;
  };

  return (
    <div className="space-y-5">
      <div className="flex flex-col gap-3 sm:flex-row sm:items-center sm:justify-between">
        <div>
          <h1 className="text-xl font-bold tracking-tight text-slate-900 dark:text-white">
            Architecture Diagrams (.mmd)
          </h1>
          <p className="text-sm text-slate-500 dark:text-slate-400">
            All {diagrams.length} populated Mermaid diagrams with interactive zoom, drag-to-pan, and theme-matched rendering.
          </p>
        </div>
        <div className="flex rounded-lg border border-slate-200 bg-white p-0.5 text-xs dark:border-slate-700 dark:bg-slate-900">
          {(['all', 'track-1', 'track-2'] as const).map((f) => (
            <button
              key={f}
              onClick={() => {
                setTrackFilter(f);
                resetView();
              }}
              className={`rounded-md px-3 py-1.5 font-medium cursor-pointer transition ${
                trackFilter === f
                  ? 'bg-slate-900 text-white dark:bg-blue-600'
                  : 'text-slate-600 hover:text-slate-900 dark:text-slate-300 dark:hover:text-white'
              }`}
            >
              {f === 'all' ? `All (${diagrams.length})` : f === 'track-1' ? 'Track 1: IAM' : 'Track 2: VPC'}
            </button>
          ))}
        </div>
      </div>

      <div className="grid grid-cols-1 gap-5 lg:grid-cols-[300px_1fr]">
        <div className="rounded-xl border border-slate-200 bg-white shadow-xs overflow-hidden self-start dark:border-slate-800 dark:bg-slate-900">
          <div className="divide-y divide-slate-100 max-h-[600px] overflow-y-auto dark:divide-slate-800">
            {filtered.map((d) => {
              const isSelected = active?.id === d.id;
              return (
                <button
                  key={d.id}
                  onClick={() => {
                    setSelectedId(d.id);
                    setShowSource(false);
                    resetView();
                  }}
                  className={`w-full px-4 py-3 text-left transition cursor-pointer ${
                    isSelected
                      ? 'bg-blue-50/80 border-l-2 border-l-blue-600 dark:bg-blue-950/50 dark:border-l-blue-400'
                      : 'hover:bg-slate-50 dark:hover:bg-slate-800/50'
                  }`}
                >
                  <div className="flex items-center gap-2">
                    <span
                      className={`rounded px-1.5 py-0.5 font-mono text-[10px] font-semibold ${
                        d.track === 'track-1'
                          ? 'bg-slate-900 text-white dark:bg-blue-600'
                          : 'bg-indigo-900 text-white dark:bg-indigo-600'
                      }`}
                    >
                      {d.taskId}
                    </span>
                    <span className="text-xs font-semibold text-slate-900 dark:text-slate-100 truncate">
                      {d.title}
                    </span>
                  </div>
                  <div className="mt-1 font-mono text-[10px] text-slate-500 dark:text-slate-400 truncate">
                    {d.path}
                  </div>
                </button>
              );
            })}
          </div>
        </div>

        {active && (
          <div className="rounded-xl border border-slate-200 bg-white shadow-xs overflow-hidden dark:border-slate-800 dark:bg-slate-900">
            <div className="flex flex-wrap items-center justify-between gap-2 border-b border-slate-200 bg-slate-50 px-5 py-3 dark:border-slate-800 dark:bg-slate-900/80">
              <div>
                <div className="text-sm font-semibold text-slate-900 dark:text-white">{active.title}</div>
                <div className="font-mono text-[11px] text-slate-500 dark:text-slate-400">{active.path}</div>
              </div>
              <div className="flex flex-wrap items-center gap-2">
                {!showSource && (
                  <div className="inline-flex items-center rounded-lg border border-slate-200 bg-white p-0.5 dark:border-slate-700 dark:bg-slate-800">
                    <button
                      onClick={() => setZoom((z) => Math.max(0.4, Number((z - 0.2).toFixed(2))))}
                      className="rounded p-1.5 text-slate-600 hover:bg-slate-100 cursor-pointer dark:text-slate-300 dark:hover:bg-slate-700"
                      title="Zoom out"
                    >
                      <ZoomOut className="h-3.5 w-3.5" />
                    </button>
                    <span className="px-2 font-mono text-[11px] text-slate-700 dark:text-slate-200 min-w-[46px] text-center">
                      {Math.round(zoom * 100)}%
                    </span>
                    <button
                      onClick={() => setZoom((z) => Math.min(2.6, Number((z + 0.2).toFixed(2))))}
                      className="rounded p-1.5 text-slate-600 hover:bg-slate-100 cursor-pointer dark:text-slate-300 dark:hover:bg-slate-700"
                      title="Zoom in"
                    >
                      <ZoomIn className="h-3.5 w-3.5" />
                    </button>
                    <button
                      onClick={resetView}
                      className="rounded p-1.5 text-slate-600 hover:bg-slate-100 cursor-pointer border-l border-slate-200 ml-0.5 dark:border-slate-700 dark:text-slate-300 dark:hover:bg-slate-700"
                      title="Reset zoom & pan"
                    >
                      <RotateCcw className="h-3.5 w-3.5" />
                    </button>
                  </div>
                )}
                <button
                  onClick={() => setShowSource((v) => !v)}
                  className="inline-flex items-center gap-1.5 rounded-lg border border-slate-200 bg-white px-3 py-1.5 text-xs font-medium text-slate-700 hover:bg-slate-50 cursor-pointer dark:border-slate-700 dark:bg-slate-800 dark:text-slate-200 dark:hover:bg-slate-700"
                >
                  {showSource ? <Eye className="h-3.5 w-3.5" /> : <Code2 className="h-3.5 w-3.5" />}
                  {showSource ? 'View Diagram' : 'Source'}
                </button>
                <button
                  onClick={() => void handleCopy()}
                  className="inline-flex items-center gap-1.5 rounded-lg border border-slate-200 bg-white px-3 py-1.5 text-xs font-medium text-slate-700 hover:bg-slate-50 cursor-pointer dark:border-slate-700 dark:bg-slate-800 dark:text-slate-200 dark:hover:bg-slate-700"
                >
                  {copied ? <Check className="h-3.5 w-3.5 text-emerald-600" /> : <Copy className="h-3.5 w-3.5" />}
                  {copied ? 'Copied' : 'Copy'}
                </button>
              </div>
            </div>

            {showSource ? (
              <div className="max-h-[560px] overflow-auto">
                <CodeViewer code={active.code} filePath={active.path} />
              </div>
            ) : (
              <div
                onPointerDown={handlePointerDown}
                onPointerMove={handlePointerMove}
                onPointerUp={handlePointerUp}
                onPointerCancel={handlePointerUp}
                onWheel={(e) => {
                  if (e.ctrlKey || e.metaKey) {
                    e.preventDefault();
                    setZoom((z) =>
                      Math.min(2.6, Math.max(0.4, Number((z + (e.deltaY < 0 ? 0.15 : -0.15)).toFixed(2)))),
                    );
                  }
                }}
                className="relative h-[520px] overflow-hidden cursor-grab active:cursor-grabbing bg-white dark:bg-slate-950 select-none flex items-center justify-center"
              >
                <div className="absolute bottom-3 right-3 z-10 inline-flex items-center gap-1.5 rounded-full border border-slate-200 bg-white/90 px-2.5 py-1 text-[10px] font-medium text-slate-500 backdrop-blur dark:border-slate-700 dark:bg-slate-900/90 dark:text-slate-400">
                  <Move className="h-3 w-3" /> Drag to pan · Use controls to zoom
                </div>
                <div
                  style={{
                    transform: `translate(${pan.x}px, ${pan.y}px) scale(${zoom})`,
                    transformOrigin: 'center center',
                    transition: dragRef.current.active ? 'none' : 'transform 120ms ease-out',
                  }}
                  className="p-8 w-full flex items-center justify-center"
                >
                  <MermaidDiagram code={active.code} theme={theme} className="w-full" />
                </div>
              </div>
            )}
          </div>
        )}
      </div>
    </div>
  );
}
