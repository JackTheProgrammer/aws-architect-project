import { useEffect, useState } from 'react';
import {
  BookOpen,
  Boxes,
  Cloud,
  FolderGit2,
  GitFork,
  GraduationCap,
  LayoutDashboard,
  Map,
  Menu,
  Moon,
  Network,
  ShieldCheck,
  Sun,
  X,
} from 'lucide-react';
import { OverviewView, type NavTab } from './components/OverviewView';
import { TerraformView } from './components/TerraformView';
import { HclGuideView } from './components/HclGuideView';
import { RoadmapView } from './components/RoadmapView';
import { IamView } from './components/IamView';
import { NetworkingView } from './components/NetworkingView';
import { DiagramsView } from './components/DiagramsView';
import { ExplorerView } from './components/ExplorerView';
import { DocsView } from './components/DocsView';
import type {
  DiagramItem,
  DocItem,
  HclConcept,
  IamData,
  NetworkingData,
  OverviewData,
  RepoFileEntry,
  RoadmapGroup,
  TerraformAnalysisData,
} from './types';

const NAV_ITEMS: Array<{ id: NavTab; label: string; icon: typeof LayoutDashboard; section?: string }> = [
  { id: 'overview', label: 'Overview', icon: LayoutDashboard, section: 'Core' },
  { id: 'terraform', label: 'HCL Analyzer', icon: Boxes, section: 'Terraform' },
  { id: 'hcl-guide', label: 'HCL Guide', icon: GraduationCap, section: 'Terraform' },
  { id: 'explorer', label: 'Code & Evidence', icon: FolderGit2, section: 'Terraform' },
  { id: 'iam', label: 'Track 1: IAM', icon: ShieldCheck, section: 'Tracks' },
  { id: 'networking', label: 'Track 2: VPC', icon: Network, section: 'Tracks' },
  { id: 'roadmap', label: 'Track 3 Roadmap', icon: Map, section: 'Tracks' },
  { id: 'diagrams', label: 'Diagrams', icon: GitFork, section: 'Reference' },
  { id: 'docs', label: 'Design Docs', icon: BookOpen, section: 'Reference' },
];

export default function App() {
  const [tab, setTab] = useState<NavTab>('overview');
  const [explorerTarget, setExplorerTarget] = useState<string | undefined>(undefined);
  const [explorerLine, setExplorerLine] = useState<number | undefined>(undefined);
  const [mobileMenuOpen, setMobileMenuOpen] = useState(false);

  const [theme, setTheme] = useState<'light' | 'dark'>(() => {
    try {
      return localStorage.getItem('rahbar-theme') === 'dark' ? 'dark' : 'light';
    } catch {
      return 'light';
    }
  });

  const [overview, setOverview] = useState<OverviewData | null>(null);
  const [terraform, setTerraform] = useState<TerraformAnalysisData | null>(null);
  const [hclConcepts, setHclConcepts] = useState<HclConcept[]>([]);
  const [roadmap, setRoadmap] = useState<RoadmapGroup[]>([]);
  const [iam, setIam] = useState<IamData | null>(null);
  const [networking, setNetworking] = useState<NetworkingData | null>(null);
  const [diagrams, setDiagrams] = useState<DiagramItem[]>([]);
  const [files, setFiles] = useState<RepoFileEntry[]>([]);
  const [docs, setDocs] = useState<DocItem[]>([]);
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState<string | null>(null);

  useEffect(() => {
    const root = document.documentElement;
    if (theme === 'dark') {
      root.classList.add('dark');
    } else {
      root.classList.remove('dark');
    }
    try {
      localStorage.setItem('rahbar-theme', theme);
    } catch {
      // ignore storage errors
    }
  }, [theme]);

  useEffect(() => {
    Promise.all([
      fetch('/api/overview').then((r) => r.json()),
      fetch('/api/terraform').then((r) => r.json()),
      fetch('/api/hcl-concepts').then((r) => r.json()),
      fetch('/api/roadmap').then((r) => r.json()),
      fetch('/api/iam').then((r) => r.json()),
      fetch('/api/networking').then((r) => r.json()),
      fetch('/api/diagrams').then((r) => r.json()),
      fetch('/api/files').then((r) => r.json()),
      fetch('/api/docs').then((r) => r.json()),
    ])
      .then(([ov, tfRes, hclRes, rmRes, iamRes, netRes, diagRes, filesRes, docsRes]) => {
        setOverview(ov);
        setTerraform(tfRes);
        setHclConcepts(hclRes);
        setRoadmap(rmRes);
        setIam(iamRes);
        setNetworking(netRes);
        setDiagrams(diagRes);
        setFiles(filesRes);
        setDocs(docsRes);
      })
      .catch(() => {
        setError('Unable to load repository data from the local server.');
      })
      .finally(() => {
        setLoading(false);
      });
  }, []);

  const handleNavigate = (nextTab: NavTab, targetPath?: string, line?: number) => {
    setTab(nextTab);
    if (targetPath) {
      setExplorerTarget(targetPath);
      setExplorerLine(line);
    }
    setMobileMenuOpen(false);
  };

  const handleOpenFile = (path: string, line?: number) => {
    handleNavigate('explorer', path, line);
  };

  const sections = ['Core', 'Terraform', 'Tracks', 'Reference'];

  const sidebarContent = (
    <div className="flex h-full flex-col">
      <div className="flex items-center gap-2.5 border-b border-slate-200 px-5 py-4 dark:border-slate-800">
        <div className="flex h-8 w-8 items-center justify-center rounded-lg bg-slate-900 text-white shrink-0 dark:bg-blue-600">
          <Cloud className="h-4 w-4" />
        </div>
        <div className="min-w-0">
          <div className="text-sm font-bold tracking-tight text-slate-900 truncate dark:text-white">
            Rahbar AWS Console
          </div>
          <div className="font-mono text-[10px] text-slate-500 truncate dark:text-slate-400">
            aws-architect-project
          </div>
        </div>
      </div>

      <nav className="flex-1 overflow-y-auto p-3 space-y-4">
        {sections.map((section) => (
          <div key={section} className="space-y-1">
            <div className="px-3 text-[10px] font-semibold uppercase tracking-wider text-slate-400 dark:text-slate-500">
              {section}
            </div>
            {NAV_ITEMS.filter((item) => item.section === section).map((item) => {
              const Icon = item.icon;
              const active = tab === item.id;
              return (
                <button
                  key={item.id}
                  onClick={() => handleNavigate(item.id)}
                  className={`flex w-full items-center gap-2.5 rounded-lg px-3 py-2 text-sm font-medium transition cursor-pointer ${
                    active
                      ? 'bg-slate-900 text-white shadow-xs dark:bg-blue-600'
                      : 'text-slate-600 hover:bg-slate-100 hover:text-slate-900 dark:text-slate-300 dark:hover:bg-slate-800 dark:hover:text-white'
                  }`}
                >
                  <Icon className="h-4 w-4 shrink-0" />
                  <span>{item.label}</span>
                </button>
              );
            })}
          </div>
        ))}
      </nav>

      {overview && (
        <div className="border-t border-slate-200 bg-slate-50 px-5 py-3.5 text-[11px] dark:border-slate-800 dark:bg-slate-950/60">
          <div className="font-semibold text-slate-700 dark:text-slate-200">Target Environment</div>
          <div className="mt-1 font-mono text-slate-500 dark:text-slate-400">Acct: {overview.accountId}</div>
          <div className="font-mono text-slate-500 dark:text-slate-400">Region: {overview.region}</div>
          <div className="font-mono text-slate-500 dark:text-slate-400 truncate">VPC: {overview.vpcId}</div>
        </div>
      )}
    </div>
  );

  return (
    <div className="flex min-h-screen bg-slate-50 text-slate-900 dark:bg-slate-950 dark:text-slate-100">
      {/* Desktop Sidebar */}
      <aside className="hidden w-64 shrink-0 border-r border-slate-200 bg-white lg:block sticky top-0 h-screen dark:border-slate-800 dark:bg-slate-900">
        {sidebarContent}
      </aside>

      {/* Mobile Drawer */}
      {mobileMenuOpen && (
        <div className="fixed inset-0 z-50 flex lg:hidden">
          <div
            className="fixed inset-0 bg-slate-900/50"
            onClick={() => setMobileMenuOpen(false)}
          />
          <aside className="relative z-10 w-64 max-w-[80vw] bg-white shadow-xl dark:bg-slate-900">
            <button
              onClick={() => setMobileMenuOpen(false)}
              className="absolute right-3 top-3 rounded-lg p-1.5 text-slate-500 hover:bg-slate-100 dark:text-slate-400 dark:hover:bg-slate-800"
              aria-label="Close menu"
            >
              <X className="h-4 w-4" />
            </button>
            {sidebarContent}
          </aside>
        </div>
      )}

      {/* Main Content */}
      <div className="flex-1 flex flex-col min-w-0">
        <header className="sticky top-0 z-30 flex items-center justify-between border-b border-slate-200 bg-white/95 backdrop-blur px-4 py-3 lg:px-8 dark:border-slate-800 dark:bg-slate-900/90">
          <div className="flex items-center gap-3">
            <button
              onClick={() => setMobileMenuOpen(true)}
              className="rounded-lg border border-slate-200 p-1.5 text-slate-700 hover:bg-slate-50 lg:hidden dark:border-slate-700 dark:text-slate-200 dark:hover:bg-slate-800"
              aria-label="Open menu"
            >
              <Menu className="h-4 w-4" />
            </button>
            <div className="text-xs font-medium text-slate-500 dark:text-slate-400">
              {NAV_ITEMS.find((i) => i.id === tab)?.label}
            </div>
          </div>

          <div className="flex items-center gap-2.5">
            {overview && (
              <div className="hidden sm:flex items-center gap-2 font-mono text-[11px] text-slate-600 dark:text-slate-300">
                <span className="rounded bg-slate-100 px-2 py-0.5 border border-slate-200 dark:bg-slate-800 dark:border-slate-700">
                  {overview.region}
                </span>
                <span className="rounded bg-slate-100 px-2 py-0.5 border border-slate-200 dark:bg-slate-800 dark:border-slate-700">
                  {overview.vpcCidr}
                </span>
              </div>
            )}
            <button
              onClick={() => setTheme((t) => (t === 'light' ? 'dark' : 'light'))}
              className="inline-flex items-center gap-1.5 rounded-lg border border-slate-200 bg-white px-2.5 py-1.5 text-xs font-medium text-slate-700 hover:bg-slate-50 cursor-pointer transition dark:border-slate-700 dark:bg-slate-800 dark:text-slate-200 dark:hover:bg-slate-700"
              title="Toggle light/dark theme"
              aria-label="Toggle theme"
            >
              {theme === 'dark' ? <Sun className="h-3.5 w-3.5 text-amber-400" /> : <Moon className="h-3.5 w-3.5 text-slate-600" />}
              <span className="hidden sm:inline">{theme === 'dark' ? 'Light' : 'Dark'}</span>
            </button>
          </div>
        </header>

        <main className="flex-1 p-4 lg:p-8 max-w-[1440px] w-full mx-auto">
          {loading ? (
            <div className="flex items-center justify-center py-24 text-sm text-slate-500 dark:text-slate-400">
              Analyzing Terraform repository and AWS verification evidence...
            </div>
          ) : error ? (
            <div className="rounded-xl border border-rose-200 bg-rose-50 p-6 text-sm text-rose-800 dark:border-rose-900 dark:bg-rose-950/40 dark:text-rose-200">
              {error}
            </div>
          ) : (
            <>
              {tab === 'overview' && overview && (
                <OverviewView data={overview} onNavigate={handleNavigate} />
              )}
              {tab === 'terraform' && terraform && (
                <TerraformView data={terraform} onOpenFile={handleOpenFile} />
              )}
              {tab === 'hcl-guide' && (
                <HclGuideView concepts={hclConcepts} onOpenFile={handleOpenFile} />
              )}
              {tab === 'iam' && iam && <IamView data={iam} />}
              {tab === 'networking' && networking && <NetworkingView data={networking} />}
              {tab === 'roadmap' && (
                <RoadmapView groups={roadmap} onOpenFile={handleOpenFile} />
              )}
              {tab === 'diagrams' && <DiagramsView diagrams={diagrams} theme={theme} />}
              {tab === 'explorer' && (
                <ExplorerView
                  files={files}
                  initialPath={explorerTarget}
                  initialLine={explorerLine}
                />
              )}
              {tab === 'docs' && <DocsView docs={docs} />}
            </>
          )}
        </main>
      </div>
    </div>
  );
}
