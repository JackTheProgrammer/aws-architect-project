import { useEffect, useId, useRef, useState } from 'react';
import mermaid from 'mermaid';

interface MermaidDiagramProps {
  code: string;
  theme?: 'light' | 'dark';
  className?: string;
}

export function MermaidDiagram({
  code,
  theme = 'light',
  className = '',
}: MermaidDiagramProps) {
  const reactId = useId();
  const containerRef = useRef<HTMLDivElement>(null);
  const [error, setError] = useState<string | null>(null);
  const [loading, setLoading] = useState(true);

  useEffect(() => {
    let cancelled = false;
    const renderDiagram = async () => {
      if (!containerRef.current || !code.trim()) return;
      setLoading(true);
      setError(null);
      try {
        mermaid.initialize({
          startOnLoad: false,
          securityLevel: 'strict',
          theme: theme === 'dark' ? 'dark' : 'neutral',
          flowchart: {
            curve: 'basis',
            padding: 16,
          },
          themeVariables:
            theme === 'dark'
              ? {
                  fontFamily: 'Inter, ui-sans-serif, system-ui, sans-serif',
                  fontSize: '13px',
                  primaryColor: '#1e293b',
                  primaryBorderColor: '#60a5fa',
                  primaryTextColor: '#f1f5f9',
                  lineColor: '#94a3b8',
                  secondaryColor: '#0f172a',
                  tertiaryColor: '#1e293b',
                }
              : {
                  fontFamily: 'Inter, ui-sans-serif, system-ui, sans-serif',
                  fontSize: '13px',
                  primaryColor: '#eff6ff',
                  primaryBorderColor: '#3b82f6',
                  primaryTextColor: '#0f172a',
                  lineColor: '#64748b',
                  secondaryColor: '#f1f5f9',
                  tertiaryColor: '#f8fafc',
                },
        });

        const safeId = `mmd-${reactId.replace(/[^a-zA-Z0-9]/g, '')}-${theme}-${Date.now()}`;
        const { svg } = await mermaid.render(safeId, code.trim());
        if (cancelled || !containerRef.current) return;
        const parser = new DOMParser();
        const doc = parser.parseFromString(svg, 'image/svg+xml');
        const svgEl = doc.documentElement;
        if (svgEl.tagName.toLowerCase() === 'svg') {
          containerRef.current.replaceChildren(document.importNode(svgEl, true));
        } else {
          setError('Unable to parse rendered SVG diagram.');
        }
      } catch (err) {
        if (!cancelled) {
          setError(err instanceof Error ? err.message : 'Diagram rendering failed');
          if (containerRef.current) {
            containerRef.current.replaceChildren();
          }
        }
      } finally {
        if (!cancelled) setLoading(false);
      }
    };
    void renderDiagram();
    return () => {
      cancelled = true;
    };
  }, [code, theme, reactId]);

  return (
    <div className={`relative ${className}`}>
      {loading && (
        <div className="flex items-center justify-center py-12 text-xs text-slate-500 dark:text-slate-400">
          Rendering diagram...
        </div>
      )}
      {error && (
        <div className="rounded-lg border border-amber-200 bg-amber-50 p-4 text-xs text-amber-900 dark:border-amber-800 dark:bg-amber-950/50 dark:text-amber-200">
          <div className="font-semibold mb-1">Could not render Mermaid diagram</div>
          <div className="font-mono text-[11px] opacity-80 mb-3">{error}</div>
          <pre className="overflow-x-auto rounded bg-white/80 p-3 text-[11px] text-slate-800 border border-amber-200 dark:bg-slate-950 dark:text-slate-200 dark:border-slate-800">
            {code}
          </pre>
        </div>
      )}
      <div
        ref={containerRef}
        className={`mermaid-container ${loading || error ? 'hidden' : 'flex items-center justify-center'}`}
      />
    </div>
  );
}
