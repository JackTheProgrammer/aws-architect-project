import React, { useEffect, useRef } from 'react';

interface CodeViewerProps {
  code: string;
  filePath?: string;
  highlightLine?: number;
  startLine?: number;
  compact?: boolean;
}

const HCL_KEYWORDS = new Set([
  'resource', 'data', 'variable', 'output', 'module', 'locals', 'terraform',
  'provider', 'for_each', 'count', 'dynamic', 'content', 'lifecycle',
  'depends_on', 'source', 'version', 'type', 'default', 'description',
  'value', 'required_providers', 'required_version', 'validation', 'condition',
  'error_message', 'for', 'in', 'if',
]);

const HCL_FUNCTIONS = new Set([
  'jsonencode', 'merge', 'concat', 'length', 'cidrsubnet', 'coalesce', 'try',
  'lookup', 'format', 'join', 'split', 'lower', 'upper', 'keys', 'values',
  'toset', 'tolist', 'tomap', 'file', 'templatefile',
]);

const SHELL_KEYWORDS = new Set([
  'if', 'then', 'else', 'elif', 'fi', 'for', 'do', 'done', 'while', 'case',
  'esac', 'function', 'return', 'exit', 'export', 'local', 'set', 'echo',
  'aws', 'terraform', 'jq', 'grep', 'awk', 'sed', 'cat', 'mkdir', 'chmod',
]);

function detectLang(filePath?: string): 'hcl' | 'json' | 'sh' | 'patch' | 'text' {
  if (!filePath) return 'hcl';
  const lower = filePath.toLowerCase();
  if (lower.endsWith('.tf') || lower.endsWith('.tfvars') || lower.endsWith('.hcl')) return 'hcl';
  if (lower.endsWith('.json')) return 'json';
  if (lower.endsWith('.sh')) return 'sh';
  if (lower.endsWith('.patch') || lower.endsWith('.diff')) return 'patch';
  return 'text';
}

function tokenizeLine(line: string, lang: 'hcl' | 'json' | 'sh' | 'patch' | 'text'): React.ReactNode {
  if (lang === 'patch') {
    if (line.startsWith('+') && !line.startsWith('+++')) {
      return <span className="text-emerald-300">{line}</span>;
    }
    if (line.startsWith('-') && !line.startsWith('---')) {
      return <span className="text-rose-300">{line}</span>;
    }
    if (line.startsWith('@@')) {
      return <span className="text-sky-300">{line}</span>;
    }
    if (line.startsWith('+++') || line.startsWith('---')) {
      return <span className="text-amber-300 font-semibold">{line}</span>;
    }
    return <span className="text-slate-300">{line}</span>;
  }

  if (lang === 'text') {
    return <span className="text-slate-200">{line}</span>;
  }

  // Handle full-line comments
  const trimmed = line.trimStart();
  if (lang === 'hcl' && (trimmed.startsWith('#') || trimmed.startsWith('//'))) {
    return <span className="text-slate-500 italic">{line}</span>;
  }
  if (lang === 'sh' && trimmed.startsWith('#')) {
    return <span className="text-slate-500 italic">{line}</span>;
  }

  const tokens: React.ReactNode[] = [];
  const regex =
    lang === 'json'
      ? /("(?:\\.|[^"\\])*"\s*:)|("(?:\\.|[^"\\])*")|\b(true|false|null)\b|(-?\d+(?:\.\d+)?)/g
      : lang === 'sh'
      ? /(#.*$)|("(?:\\.|[^"\\])*"|'(?:\\.|[^'\\])*')|(\$\{?[A-Za-z_][A-Za-z0-9_]*\}?)|\b([A-Za-z_][A-Za-z0-9_-]*)\b/g
      : /(#.*$|\/\/.*$)|("(?:\\.|[^"\\])*")|\b(true|false|null)\b|(\b\d+(?:\.\d+)?\b)|(\b[A-Za-z_][A-Za-z0-9_]*\b(?=\s*\())|(\b[A-Za-z_][A-Za-z0-9_.-]*\b)/g;

  let last = 0;
  let match: RegExpExecArray | null;
  let key = 0;

  while ((match = regex.exec(line)) !== null) {
    if (match.index > last) {
      tokens.push(
        <span key={key++} className="text-slate-300">
          {line.slice(last, match.index)}
        </span>,
      );
    }

    const full = match[0];
    if (lang === 'json') {
      if (match[1]) {
        tokens.push(<span key={key++} className="text-sky-300">{full}</span>);
      } else if (match[2]) {
        tokens.push(<span key={key++} className="text-emerald-300">{full}</span>);
      } else if (match[3]) {
        tokens.push(<span key={key++} className="text-amber-300">{full}</span>);
      } else {
        tokens.push(<span key={key++} className="text-violet-300">{full}</span>);
      }
    } else if (lang === 'sh') {
      if (match[1]) {
        tokens.push(<span key={key++} className="text-slate-500 italic">{full}</span>);
      } else if (match[2]) {
        tokens.push(<span key={key++} className="text-emerald-300">{full}</span>);
      } else if (match[3]) {
        tokens.push(<span key={key++} className="text-amber-300">{full}</span>);
      } else if (SHELL_KEYWORDS.has(full)) {
        tokens.push(<span key={key++} className="text-sky-300 font-semibold">{full}</span>);
      } else {
        tokens.push(<span key={key++} className="text-slate-200">{full}</span>);
      }
    } else {
      if (match[1]) {
        tokens.push(<span key={key++} className="text-slate-500 italic">{full}</span>);
      } else if (match[2]) {
        tokens.push(<span key={key++} className="text-emerald-300">{full}</span>);
      } else if (match[3]) {
        tokens.push(<span key={key++} className="text-amber-300">{full}</span>);
      } else if (match[4]) {
        tokens.push(<span key={key++} className="text-violet-300">{full}</span>);
      } else if (match[5]) {
        tokens.push(
          <span
            key={key++}
            className={HCL_FUNCTIONS.has(full) ? 'text-amber-200 font-medium' : 'text-cyan-300'}
          >
            {full}
          </span>,
        );
      } else if (HCL_KEYWORDS.has(full)) {
        tokens.push(<span key={key++} className="text-sky-300 font-semibold">{full}</span>);
      } else if (full.startsWith('aws_')) {
        tokens.push(<span key={key++} className="text-indigo-300">{full}</span>);
      } else if (full.startsWith('var.') || full.startsWith('local.') || full.startsWith('module.') || full.startsWith('data.') || full.startsWith('each.')) {
        tokens.push(<span key={key++} className="text-teal-300">{full}</span>);
      } else {
        tokens.push(<span key={key++} className="text-slate-200">{full}</span>);
      }
    }

    last = match.index + full.length;
  }

  if (last < line.length) {
    tokens.push(
      <span key={key++} className="text-slate-300">
        {line.slice(last)}
      </span>,
    );
  }

  return tokens;
}

export function CodeViewer({
  code,
  filePath,
  highlightLine,
  startLine = 1,
  compact = false,
}: CodeViewerProps) {
  const lang = detectLang(filePath);
  const lines = code.split(/\r?\n/);
  const activeRef = useRef<HTMLDivElement>(null);

  useEffect(() => {
    if (highlightLine && activeRef.current) {
      activeRef.current.scrollIntoView({ behavior: 'smooth', block: 'center' });
    }
  }, [highlightLine, code]);

  return (
    <div
      className={`overflow-auto bg-slate-950 font-mono ${
        compact ? 'text-[11px] leading-relaxed p-3 rounded-lg border border-slate-800' : 'text-xs leading-6 py-3'
      }`}
    >
      {lines.map((line, idx) => {
        const lineNo = startLine + idx;
        const isHighlighted = highlightLine === lineNo;
        const patchBg =
          lang === 'patch' && line.startsWith('+') && !line.startsWith('+++')
            ? 'bg-emerald-950/50'
            : lang === 'patch' && line.startsWith('-') && !line.startsWith('---')
            ? 'bg-rose-950/50'
            : '';

        return (
          <div
            key={lineNo}
            ref={isHighlighted ? activeRef : undefined}
            className={`flex min-w-max px-3 ${
              isHighlighted
                ? 'bg-blue-900/50 border-l-2 border-l-blue-400'
                : patchBg
                ? `${patchBg} border-l-2 border-l-transparent`
                : 'border-l-2 border-l-transparent hover:bg-slate-900/60'
            }`}
          >
            <span className="w-10 pr-4 text-right select-none text-slate-600 shrink-0">
              {lineNo}
            </span>
            <span className="whitespace-pre">{tokenizeLine(line, lang)}</span>
          </div>
        );
      })}
    </div>
  );
}
