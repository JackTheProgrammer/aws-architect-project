import express, { type Request, type Response } from 'express';
import fs from 'node:fs/promises';
import path from 'node:path';
import { existsSync } from 'node:fs';
import { fileURLToPath } from 'node:url';
import { analyzeTerraform, buildHclConcepts, buildRoadmap } from './hclAnalyzer.ts';

const __filename = fileURLToPath(import.meta.url);
const __dirname = path.dirname(__filename);
const ROOT_DIR = __dirname;
const PORT = Number(process.env.PORT) || 3000;
const isProd = process.env.NODE_ENV === 'production';

const ALLOWED_TOP_DIRS = new Set([
  'diagrams',
  'docs',
  'environments',
  'evidence',
  'modules',
  'scripts',
  'tasks',
]);

const ALLOWED_ROOT_FILES = new Set([
  'main.tf',
  'outputs.tf',
  'providers.tf',
  'variables.tf',
  'versions.tf',
  'terraform.tfvars.example',
  'README.md',
  'dev-notes.md',
  '.gitignore',
]);

async function readSafeText(relPath: string): Promise<string> {
  const full = path.resolve(ROOT_DIR, relPath);
  if (!full.startsWith(ROOT_DIR + path.sep)) return '';
  try {
    return await fs.readFile(full, 'utf-8');
  } catch {
    return '';
  }
}

function isAllowedRepoPath(relPath: string): boolean {
  const normalized = path.posix.normalize(relPath.replace(/\\/g, '/')).replace(/^\/+/, '');
  if (!normalized || normalized.includes('..') || normalized.startsWith('.git')) {
    return false;
  }
  const parts = normalized.split('/');
  if (parts.length === 1) {
    return ALLOWED_ROOT_FILES.has(parts[0]);
  }
  return ALLOWED_TOP_DIRS.has(parts[0]);
}

async function listRepoFiles(dirRel: string, acc: Array<{
  path: string;
  name: string;
  category: string;
  size: number;
  extension: string;
  empty: boolean;
}>): Promise<void> {
  const fullDir = path.join(ROOT_DIR, dirRel);
  if (!existsSync(fullDir)) return;
  const entries = await fs.readdir(fullDir, { withFileTypes: true });
  for (const entry of entries) {
    const childRel = path.posix.join(dirRel, entry.name);
    if (entry.isDirectory()) {
      await listRepoFiles(childRel, acc);
    } else if (entry.isFile()) {
      const stat = await fs.stat(path.join(ROOT_DIR, childRel));
      const category = childRel.split('/')[0] || 'root';
      acc.push({
        path: childRel,
        name: entry.name,
        category,
        size: stat.size,
        extension: path.extname(entry.name).toLowerCase() || 'txt',
        empty: stat.size === 0,
      });
    }
  }
}

function parseAsciiTableRows(block: string): string[][] {
  const rows: string[][] = [];
  for (const line of block.split(/\r?\n/)) {
    const trimmed = line.trim();
    if (!trimmed.startsWith('|') || !trimmed.endsWith('|')) continue;
    if (trimmed.includes('+-') || trimmed.includes('-+')) continue;
    const cells = trimmed
      .slice(1, -1)
      .split('|')
      .map((c) => c.trim());
    rows.push(cells);
  }
  return rows;
}

function parseCsvLine(line: string): string[] {
  const result: string[] = [];
  let current = '';
  let inQuotes = false;
  for (let i = 0; i < line.length; i++) {
    const ch = line[i];
    if (ch === '"') {
      inQuotes = !inQuotes;
    } else if (ch === ',' && !inQuotes) {
      result.push(current.trim());
      current = '';
    } else {
      current += ch;
    }
  }
  result.push(current.trim());
  return result;
}

async function parseIamData() {
  const [
    i2Raw,
    i2ReportRaw,
    i3CsvRaw,
    i5Raw,
    i7CredCsv,
    i7Diff,
    i7Before,
    i7After,
    i7Verify,
    i8Raw,
  ] = await Promise.all([
    readSafeText('evidence/track-1/I2/I2-persona-matrix-results.txt'),
    readSafeText('evidence/track-1/I2/I2-completion-report.txt'),
    readSafeText('evidence/track-1/I3/policy-access-matrix.csv'),
    readSafeText('evidence/track-1/I5/abac-matrix-results.txt'),
    readSafeText('evidence/track-1/I7/iam-credential-report.csv'),
    readSafeText('evidence/track-1/I7/policy-shrink-diff.patch'),
    readSafeText('evidence/track-1/I7/policy-before-broad.json'),
    readSafeText('evidence/track-1/I7/policy-after-shrunk.json'),
    readSafeText('evidence/track-1/I7/offboarding-verification.txt'),
    readSafeText('evidence/track-1/I8/incident-fixes-verification.txt'),
  ]);

  const i2Matrix: Array<{ role: string; action: string; env: string; decision: string; result: string }> = [];
  const roleSet = new Set<string>();
  for (const line of i2Raw.split(/\r?\n/)) {
    const m = line.match(/^(Rahbar-[A-Za-z0-9-]+)\s+([a-z0-9]+:[A-Za-z0-9*]+)\s+([a-z]+)\s+([a-zA-Z]+)\s+(PASS|FAIL)/);
    if (m) {
      roleSet.add(m[1]);
      i2Matrix.push({ role: m[1], action: m[2], env: m[3], decision: m[4], result: m[5] });
    }
  }

  const i2Deviations: string[] = [];
  for (const line of i2ReportRaw.split(/\r?\n/)) {
    if (
      line.includes('NOT IMPLEMENTED') ||
      line.includes('NOT TESTED') ||
      line.includes('DESIGN DOCUMENTED')
    ) {
      i2Deviations.push(line.trim());
    }
  }

  const i3Lines = i3CsvRaw.split(/\r?\n/).map((l) => l.trim()).filter(Boolean);
  const i3Matrix = i3Lines.slice(1).map((line) => {
    const [workload = '', test = '', prefix = '', decision = '', result = ''] = parseCsvLine(line);
    return { workload, test, prefix, decision, result };
  });

  const i5Matrix: Array<{ scenario: string; principal: string; action: string; decision: string; result: string }> = [];
  for (const line of i5Raw.split(/\r?\n/)) {
    if (!line.includes('|')) continue;
    const parts = line.split('|').map((p) => p.trim());
    if (parts.length === 5 && (parts[4] === 'PASS' || parts[4] === 'FAIL')) {
      i5Matrix.push({
        scenario: parts[0],
        principal: parts[1],
        action: parts[2],
        decision: parts[3],
        result: parts[4],
      });
    }
  }

  const credLines = i7CredCsv.split(/\r?\n/).map((l) => l.trim()).filter(Boolean);
  const i7Users = credLines.slice(1).map((line) => {
    const cols = parseCsvLine(line);
    return {
      user: cols[0] || '',
      arn: cols[1] || '',
      created: cols[2] || '',
      passwordEnabled: cols[3] === 'true',
      mfaActive: cols[7] === 'true',
      accessKey1Active: cols[8] === 'true',
      accessKey1LastUsedService: cols[12] || 'N/A',
    };
  });

  const i8Incidents: Array<{ id: string; title: string; broken: string; fixed: string }> = [];
  for (const line of i8Raw.split(/\r?\n/)) {
    const m = line.match(/^(Incident\s+\d+)\s*\(([^)]+)\)\s*\|\s*Broken:\s*(.+?)\s*->\s*Fixed:\s*(.+)$/);
    if (m) {
      i8Incidents.push({
        id: m[1],
        title: m[2],
        broken: m[3].trim(),
        fixed: m[4].trim(),
      });
    }
  }

  return {
    i2Matrix,
    i2Deviations,
    i2Roles: Array.from(roleSet),
    i3Matrix,
    i5Matrix,
    i7Users,
    i7DiffPatch: i7Diff,
    i7BeforeJson: i7Before,
    i7AfterJson: i7After,
    i7OffboardingProof: i7Verify,
    i8Incidents,
  };
}

async function parseNetworkingData() {
  const [n1Raw, n3Raw, n4Raw, n5Raw, n6Raw, n8Raw] = await Promise.all([
    readSafeText('evidence/track-2/N1/n1-vpc-verification.txt'),
    readSafeText('evidence/track-2/N3/n3-nat-verification.txt'),
    readSafeText('evidence/track-2/N4/n4-security-verification.txt'),
    readSafeText('evidence/track-2/N5/n5-ssm-endpoint-verification.txt'),
    readSafeText('evidence/track-2/N6/n6-bpa-verification.txt'),
    readSafeText('evidence/track-2/N8/n8-ipv6-verification.txt'),
  ]);

  const subnetsSection = n1Raw.split('3. All 9 Subnets')[1] || '';
  const subnetRows = parseAsciiTableRows(subnetsSection).slice(2);
  const subnets = subnetRows
    .filter((r) => r.length >= 6 && r[0].startsWith('ap-'))
    .map((r) => ({
      az: r[0],
      availableIps: Number(r[1]) || 0,
      cidr: r[2],
      name: r[3],
      publicIp: r[4].toLowerCase() === 'true',
      tier: r[5],
    }))
    .sort((a, b) => a.cidr.localeCompare(b.cidr, undefined, { numeric: true }));

  const vpcId = n1Raw.match(/VPC ID:\s*(vpc-[a-z0-9]+)/)?.[1] || 'vpc-0155b01cb79f28b39';
  const igwId = n1Raw.match(/(igw-[a-z0-9]+)/)?.[1] || 'igw-00a180384e4cb4e5f';
  const natId = n3Raw.match(/(nat-[a-z0-9]+)/)?.[1] || 'nat-054480a3bb2a128c5';
  const natPublicIp = n3Raw.match(/PublicIp\s*\|\s*([0-9.]+)/)?.[1] || '';
  const natPrivateIp = n3Raw.match(/PrivateIp\s*\|\s*([0-9.]+)/)?.[1] || '';
  const natSubnetId = n3Raw.match(/SubnetId\s*\|\s*(subnet-[a-z0-9]+)/)?.[1] || '';
  const ipv6Cidr = n8Raw.match(/Assigned IPv6 \/56 CIDR:\s*([^\s|]+)/)?.[1] || '2406:da1c:1431:eb00::/56';
  const eigwId = n8Raw.match(/(eigw-[a-z0-9]+)/)?.[1] || 'eigw-06d05b43689813c1d';
  const s3EndpointId = n5Raw.match(/(vpce-[a-z0-9]+)/)?.[1] || 'vpce-0c49214804567802d';
  const s3EndpointService = n5Raw.match(/"Service":\s*"([^"]+)"/)?.[1] || 'com.amazonaws.ap-southeast-2.s3';
  const flowLogId = n4Raw.match(/(fl-[a-z0-9]+)/)?.[1] || 'fl-0694d8e31efe3f4d1';
  const flowLogDestination = n4Raw.match(/(\/aws\/vpc\/[^\s|]+)/)?.[1] || '/aws/vpc/rahbar-flow-logs';
  const flowLogStatus = n4Raw.includes('ACTIVE') ? 'ACTIVE' : 'UNKNOWN';

  let securityGroups: Array<{
    name: string;
    id: string;
    ingress: Array<{ from: number; to: number; proto: string; sourceSg: string | null; sourceCidr: string | null }>;
  }> = [];
  const sgJsonMatch = n4Raw.match(/1\. Chained Security Groups[^:]*:\s*(\[[\s\S]*?\])\s*\n\s*2\./);
  if (sgJsonMatch) {
    try {
      const parsed = JSON.parse(sgJsonMatch[1]);
      securityGroups = parsed.map((sg: Record<string, unknown>) => ({
        name: String(sg.Name || ''),
        id: String(sg.Id || ''),
        ingress: Array.isArray(sg.Ingress)
          ? sg.Ingress.map((rule: Record<string, unknown>) => ({
              from: Number(rule.From || 0),
              to: Number(rule.To || 0),
              proto: String(rule.Proto || 'tcp'),
              sourceSg: rule.SourceSG ? String(rule.SourceSG) : null,
              sourceCidr: rule.SourceCIDR ? String(rule.SourceCIDR) : null,
            }))
          : [],
      }));
    } catch {
      securityGroups = [];
    }
  }

  const naclId = n4Raw.match(/(acl-[a-z0-9]+)/)?.[1] || 'acl-09fb297c8ceddd174';
  const naclRules = [
    { rule: 100, direction: 'Ingress' as const, action: 'allow', cidr: '10.20.8.0/21', proto: 'TCP (6)', ports: '5432' },
    { rule: 110, direction: 'Ingress' as const, action: 'allow', cidr: '10.20.8.0/21', proto: 'TCP (6)', ports: '1024-65535' },
    { rule: 200, direction: 'Ingress' as const, action: 'deny', cidr: '0.0.0.0/0', proto: 'ALL (-1)', ports: 'All' },
    { rule: 100, direction: 'Egress' as const, action: 'allow', cidr: '10.20.8.0/21', proto: 'TCP (6)', ports: '1024-65535' },
    { rule: 200, direction: 'Egress' as const, action: 'deny', cidr: '0.0.0.0/0', proto: 'ALL (-1)', ports: 'All' },
  ];

  const bpaMode = n6Raw.match(/"InternetGatewayBlockMode":\s*"([^"]+)"/)?.[1] || 'block-bidirectional';
  const bpaExclusionId = n6Raw.match(/"ExclusionId":\s*"([^"]+)"/)?.[1] || 'vpcbpa-exclude-0e8c038fb7d255f2c';
  const bpaExclusionMode = n6Raw.match(/"InternetGatewayExclusionMode":\s*"([^"]+)"/)?.[1] || 'allow-bidirectional';
  const bpaExclusionReason =
    n6Raw.match(/"Key":\s*"Reason",\s*"Value":\s*"([^"]+)"/)?.[1] ||
    'Permits Public ALB and NAT Gateway ingress/egress while blocking unapproved VPCs';

  const routeTables = [
    {
      id: 'rtb-public (IGW)',
      label: 'Public Subnets (AZ a/b/c)',
      routes: [
        { ipv4Dest: '10.20.0.0/16', ipv6Dest: '—', prefixList: '—', state: 'active', target: 'local' },
        { ipv4Dest: '0.0.0.0/0', ipv6Dest: '—', prefixList: '—', state: 'active', target: igwId },
      ],
    },
    {
      id: 'rtb-00b4ffca032c65d1b',
      label: 'Private App Subnets (AZ a/b/c)',
      routes: [
        { ipv4Dest: '10.20.0.0/16', ipv6Dest: '—', prefixList: '—', state: 'active', target: 'local' },
        { ipv4Dest: '0.0.0.0/0', ipv6Dest: '—', prefixList: '—', state: 'active', target: natId },
        { ipv4Dest: '—', ipv6Dest: ipv6Cidr, prefixList: '—', state: 'active', target: 'local' },
        { ipv4Dest: '—', ipv6Dest: '::/0', prefixList: '—', state: 'active', target: eigwId },
        { ipv4Dest: '—', ipv6Dest: '—', prefixList: 'pl-6ca54005', state: 'active', target: s3EndpointId },
      ],
    },
    {
      id: 'rtb-08e1fd5d2ac928c8f',
      label: 'Isolated DB Subnets (AZ a/b/c)',
      routes: [
        { ipv4Dest: '10.20.0.0/16', ipv6Dest: '—', prefixList: '—', state: 'active', target: 'local' },
        { ipv4Dest: '—', ipv6Dest: ipv6Cidr, prefixList: '—', state: 'active', target: 'local' },
        { ipv4Dest: '—', ipv6Dest: '—', prefixList: 'pl-6ca54005', state: 'active', target: s3EndpointId },
      ],
    },
  ];

  const sshEmpty = n5Raw.includes('4. Zero SSH Port 22 Exposure') && n5Raw.trim().endsWith('[]');

  return {
    vpcId,
    vpcCidr: '10.20.0.0/16',
    ipv6Cidr,
    igwId,
    natId,
    natPublicIp,
    natPrivateIp,
    natSubnetId,
    eigwId,
    s3EndpointId,
    s3EndpointService,
    flowLogId,
    flowLogDestination,
    flowLogStatus,
    bpaMode,
    bpaExclusionId,
    bpaExclusionMode,
    bpaExclusionReason,
    sshPort22Rules: sshEmpty ? 0 : -1,
    subnets,
    securityGroups,
    routeTables,
    naclId,
    naclRules,
  };
}

async function getAllDiagrams() {
  const dir = path.join(ROOT_DIR, 'diagrams');
  if (!existsSync(dir)) return [];
  const entries = await fs.readdir(dir);
  const mmdFiles = entries.filter((f) => f.endsWith('.mmd')).sort();
  const titleMap: Record<string, { title: string; taskId: string; track: 'track-1' | 'track-2' }> = {
    'track-1-I3-workload-identity.mmd': { title: 'Workload Identity & Instance Profiles', taskId: 'I3', track: 'track-1' },
    'track-1-I5-abac.mmd': { title: 'ABAC Squad Isolation Model', taskId: 'I5', track: 'track-1' },
    'track-1-I7-offboarding.mmd': { title: 'Contractor Offboarding & Continuity', taskId: 'I7', track: 'track-1' },
    'track-1-I8-incidents.mmd': { title: 'Live IAM Incident Fixes', taskId: 'I8', track: 'track-1' },
    'track-2-N1-vpc-layout.mmd': { title: 'VPC 3-AZ Subnet Layout', taskId: 'N1', track: 'track-2' },
    'track-2-N2-routing.mmd': { title: 'Tiered Route Table Separation', taskId: 'N2', track: 'track-2' },
    'track-2-N3-nat-egress.mmd': { title: 'Private IPv4 NAT Gateway Egress', taskId: 'N3', track: 'track-2' },
    'track-2-N4-defense-in-depth.mmd': { title: 'Chained SGs, NACLs & Flow Logs', taskId: 'N4', track: 'track-2' },
    'track-2-N5-ssm-endpoints.mmd': { title: 'Bastion-Free SSM & S3 Endpoint', taskId: 'N5', track: 'track-2' },
    'track-2-N6-block-public-access.mmd': { title: 'VPC Block Public Access Guardrail', taskId: 'N6', track: 'track-2' },
    'track-2-N8-dual-stack-ipv6.mmd': { title: 'Dual-Stack IPv6 & Egress-Only IGW', taskId: 'N8', track: 'track-2' },
  };

  const results = [];
  for (const file of mmdFiles) {
    const code = await readSafeText(path.posix.join('diagrams', file));
    if (!code.trim()) continue;
    const meta = titleMap[file] || {
      title: file.replace(/\.mmd$/, ''),
      taskId: file,
      track: file.startsWith('track-1') ? 'track-1' : 'track-2',
    };
    results.push({
      id: file.replace(/\.mmd$/, ''),
      name: file,
      title: meta.title,
      track: meta.track,
      taskId: meta.taskId,
      path: `diagrams/${file}`,
      code,
    });
  }
  return results;
}

const app = express();
app.disable('x-powered-by');
app.use(express.json());

app.get('/api/overview', async (_req: Request, res: Response) => {
  try {
    const [iam, net, diagrams] = await Promise.all([
      parseIamData(),
      parseNetworkingData(),
      getAllDiagrams(),
    ]);
    const files: Array<{ path: string; name: string; category: string; size: number; extension: string; empty: boolean }> = [];
    for (const dir of ALLOWED_TOP_DIRS) {
      await listRepoFiles(dir, files);
    }
    for (const rootFile of ALLOWED_ROOT_FILES) {
      const full = path.join(ROOT_DIR, rootFile);
      if (existsSync(full)) {
        const stat = await fs.stat(full);
        files.push({
          path: rootFile,
          name: rootFile,
          category: 'root',
          size: stat.size,
          extension: path.extname(rootFile).toLowerCase() || 'txt',
          empty: stat.size === 0,
        });
      }
    }

    const moduleDirs = await fs.readdir(path.join(ROOT_DIR, 'modules'), { withFileTypes: true }).catch(() => []);
    const envDirs = await fs.readdir(path.join(ROOT_DIR, 'environments'), { withFileTypes: true }).catch(() => []);

    const tasks = [
      { id: 'I1', track: 'track-1' as const, title: 'Account Baseline & Hygiene', status: 'documented' as const, evidenceCount: 1, hasDiagram: false, designPath: 'tasks/track-1-iam/I1/collect-i1-evidence.sh' },
      { id: 'I2', track: 'track-1' as const, title: 'Role-Based Workforce IAM', status: 'partial' as const, note: 'MFA enrollment & Identity Center documented as lab deviations', evidenceCount: 8, hasDiagram: false, designPath: 'docs/track-1-I2-design-decisions.md' },
      { id: 'I3', track: 'track-1' as const, title: 'Workload Identity & S3 Isolation', status: 'verified' as const, evidenceCount: 16, hasDiagram: true, diagramPath: 'diagrams/track-1-I3-workload-identity.mmd', designPath: 'tasks/track-1-iam/I3/design.md' },
      { id: 'I5', track: 'track-1' as const, title: 'ABAC Squad Isolation', status: 'verified' as const, evidenceCount: 4, hasDiagram: true, diagramPath: 'diagrams/track-1-I5-abac.mmd', designPath: 'tasks/track-1-iam/I5/design.md' },
      { id: 'I7', track: 'track-1' as const, title: 'Access Review & Offboarding', status: 'verified' as const, evidenceCount: 5, hasDiagram: true, diagramPath: 'diagrams/track-1-I7-offboarding.mmd', designPath: 'tasks/track-1-iam/I7/design.md' },
      { id: 'I8', track: 'track-1' as const, title: 'Live IAM Incident Fixes', status: 'verified' as const, evidenceCount: 1, hasDiagram: true, diagramPath: 'diagrams/track-1-I8-incidents.mmd', designPath: 'tasks/track-1-iam/I8/design.md' },
      { id: 'N1', track: 'track-2' as const, title: 'VPC & 9-Subnet 3-AZ Layout', status: 'verified' as const, evidenceCount: 3, hasDiagram: true, diagramPath: 'diagrams/track-2-N1-vpc-layout.mmd', designPath: 'tasks/track-2-networking/N1/design.md' },
      { id: 'N2', track: 'track-2' as const, title: 'Tiered Route Tables', status: 'verified' as const, evidenceCount: 3, hasDiagram: true, diagramPath: 'diagrams/track-2-N2-routing.mmd', designPath: 'tasks/track-2-networking/N2/design.md' },
      { id: 'N3', track: 'track-2' as const, title: 'NAT Gateway IPv4 Egress', status: 'verified' as const, evidenceCount: 3, hasDiagram: true, diagramPath: 'diagrams/track-2-N3-nat-egress.mmd', designPath: 'tasks/track-2-networking/N3/design.md' },
      { id: 'N4', track: 'track-2' as const, title: 'Defense-in-Depth SGs, NACLs & Flow Logs', status: 'verified' as const, evidenceCount: 3, hasDiagram: true, diagramPath: 'diagrams/track-2-N4-defense-in-depth.mmd', designPath: 'tasks/track-2-networking/N4/design.md' },
      { id: 'N5', track: 'track-2' as const, title: 'Bastion-Free SSM & S3 Endpoint', status: 'verified' as const, evidenceCount: 3, hasDiagram: true, diagramPath: 'diagrams/track-2-N5-ssm-endpoints.mmd', designPath: 'tasks/track-2-networking/N5/design.md' },
      { id: 'N6', track: 'track-2' as const, title: 'VPC Block Public Access', status: 'verified' as const, evidenceCount: 4, hasDiagram: true, diagramPath: 'diagrams/track-2-N6-block-public-access.mmd', designPath: 'tasks/track-2-networking/N6/design.md' },
      { id: 'N8', track: 'track-2' as const, title: 'Dual-Stack IPv6 & Egress-Only IGW', status: 'verified' as const, evidenceCount: 3, hasDiagram: true, diagramPath: 'diagrams/track-2-N8-dual-stack-ipv6.mmd', designPath: 'tasks/track-2-networking/N8/design.md' },
    ];

    res.json({
      projectName: 'Rahbar Logistics — AWS Architect Project',
      accountId: '036033293082',
      region: 'ap-southeast-2',
      vpcId: net.vpcId,
      vpcCidr: net.vpcCidr,
      ipv6Cidr: net.ipv6Cidr,
      stats: {
        totalRepoFiles: files.length,
        populatedFiles: files.filter((f) => !f.empty).length,
        terraformModules: moduleDirs.filter((d) => d.isDirectory()).length,
        terraformEnvironments: envDirs.filter((d) => d.isDirectory()).length,
        mermaidDiagrams: diagrams.length,
        iamMatrixPassed: iam.i2Matrix.filter((r) => r.result === 'PASS').length,
        iamMatrixTotal: iam.i2Matrix.length,
        workloadTestsPassed: iam.i3Matrix.filter((r) => r.result === 'PASS').length,
        workloadTestsTotal: iam.i3Matrix.length,
        abacTestsPassed: iam.i5Matrix.filter((r) => r.result === 'PASS').length,
        abacTestsTotal: iam.i5Matrix.length,
        incidentsFixed: iam.i8Incidents.length,
        subnetsCount: net.subnets.length,
        azCount: new Set(net.subnets.map((s) => s.az)).size || 3,
      },
      tasks,
    });
  } catch (err) {
    console.error(err);
    res.status(500).json({ error: 'Failed to load repository overview' });
  }
});

app.get('/api/iam', async (_req: Request, res: Response) => {
  try {
    res.json(await parseIamData());
  } catch (err) {
    console.error(err);
    res.status(500).json({ error: 'Failed to parse IAM evidence' });
  }
});

app.get('/api/networking', async (_req: Request, res: Response) => {
  try {
    res.json(await parseNetworkingData());
  } catch (err) {
    console.error(err);
    res.status(500).json({ error: 'Failed to parse networking evidence' });
  }
});

app.get('/api/diagrams', async (_req: Request, res: Response) => {
  try {
    res.json(await getAllDiagrams());
  } catch (err) {
    console.error(err);
    res.status(500).json({ error: 'Failed to load diagrams' });
  }
});

app.get('/api/files', async (_req: Request, res: Response) => {
  try {
    const files: Array<{ path: string; name: string; category: string; size: number; extension: string; empty: boolean }> = [];
    for (const dir of ALLOWED_TOP_DIRS) {
      await listRepoFiles(dir, files);
    }
    for (const rootFile of ALLOWED_ROOT_FILES) {
      const full = path.join(ROOT_DIR, rootFile);
      if (existsSync(full)) {
        const stat = await fs.stat(full);
        files.push({
          path: rootFile,
          name: rootFile,
          category: 'root',
          size: stat.size,
          extension: path.extname(rootFile).toLowerCase() || 'txt',
          empty: stat.size === 0,
        });
      }
    }
    files.sort((a, b) => a.path.localeCompare(b.path));
    res.json(files);
  } catch (err) {
    console.error(err);
    res.status(500).json({ error: 'Failed to list repository files' });
  }
});

app.get('/api/file', async (req: Request, res: Response) => {
  const relPath = typeof req.query.path === 'string' ? req.query.path : '';
  if (!isAllowedRepoPath(relPath)) {
    res.status(400).json({ error: 'Invalid or disallowed file path' });
    return;
  }
  const full = path.resolve(ROOT_DIR, relPath);
  if (!full.startsWith(ROOT_DIR + path.sep)) {
    res.status(400).json({ error: 'Path traversal blocked' });
    return;
  }
  try {
    const stat = await fs.stat(full);
    if (!stat.isFile()) {
      res.status(404).json({ error: 'Not a file' });
      return;
    }
    const maxBytes = 250 * 1024;
    const raw = await fs.readFile(full, 'utf-8');
    const truncated = stat.size > maxBytes;
    res.json({
      path: relPath,
      size: stat.size,
      truncated,
      content: truncated ? raw.slice(0, maxBytes) + '\n\n... [truncated at 250KB]' : raw,
    });
  } catch {
    res.status(404).json({ error: 'File not found' });
  }
});

app.get('/api/docs', async (_req: Request, res: Response) => {
  const docSpecs = [
    { id: 'readme', title: 'README — Portfolio Overview', category: 'Project Root', path: 'README.md' },
    { id: 'dev-notes', title: 'Dev Notes — Engineering Lab Log', category: 'Project Root', path: 'dev-notes.md' },
    { id: 't1-qa', title: 'Track 1 — IAM Design Q&A', category: 'Track 1: IAM', path: 'tasks/track-1-iam/design-questions.md' },
    { id: 't2-qa', title: 'Track 2 — Networking Design Q&A', category: 'Track 2: Networking', path: 'tasks/track-2-networking/design-questions.md' },
    { id: 'i2-decisions', title: 'I2 — Identity Design Decisions', category: 'Track 1: IAM', path: 'docs/track-1-I2-design-decisions.md' },
    { id: 'i2-deviations', title: 'I2 — Deviation Record', category: 'Track 1: IAM', path: 'docs/track-1-I2-deviation-record.md' },
    { id: 'i3-design', title: 'I3 — Workload Identity Design', category: 'Track 1: IAM', path: 'tasks/track-1-iam/I3/design.md' },
    { id: 'i3-temp', title: 'I3 — Temporary Credentials Design', category: 'Track 1: IAM', path: 'evidence/track-1/I3/temporary-credentials-design.md' },
    { id: 'i5-design', title: 'I5 — ABAC Squad Isolation Design', category: 'Track 1: IAM', path: 'tasks/track-1-iam/I5/design.md' },
    { id: 'i7-design', title: 'I7 — Access Review & Offboarding Design', category: 'Track 1: IAM', path: 'tasks/track-1-iam/I7/design.md' },
    { id: 'i8-design', title: 'I8 — IAM Incidents Design', category: 'Track 1: IAM', path: 'tasks/track-1-iam/I8/design.md' },
    { id: 'n1-design', title: 'N1 — VPC Layout Design', category: 'Track 2: Networking', path: 'tasks/track-2-networking/N1/design.md' },
    { id: 'n2-design', title: 'N2 — Routing Design', category: 'Track 2: Networking', path: 'tasks/track-2-networking/N2/design.md' },
    { id: 'n3-design', title: 'N3 — NAT Egress Design', category: 'Track 2: Networking', path: 'tasks/track-2-networking/N3/design.md' },
    { id: 'n4-design', title: 'N4 — Defense-in-Depth Design', category: 'Track 2: Networking', path: 'tasks/track-2-networking/N4/design.md' },
    { id: 'n5-design', title: 'N5 — SSM & S3 Endpoint Design', category: 'Track 2: Networking', path: 'tasks/track-2-networking/N5/design.md' },
    { id: 'iam-readme', title: 'Terraform Module: IAM', category: 'Modules', path: 'modules/iam/README.md' },
  ];

  const items = [];
  for (const spec of docSpecs) {
    const content = await readSafeText(spec.path);
    if (content.trim()) {
      items.push({ ...spec, content });
    }
  }
  res.json(items);
});

app.get('/api/terraform', async (_req: Request, res: Response) => {
  try {
    res.json(await analyzeTerraform(ROOT_DIR));
  } catch (err) {
    console.error(err);
    res.status(500).json({ error: 'Failed to analyze Terraform modules' });
  }
});

app.get('/api/hcl-concepts', async (_req: Request, res: Response) => {
  try {
    res.json(await buildHclConcepts(ROOT_DIR));
  } catch (err) {
    console.error(err);
    res.status(500).json({ error: 'Failed to build HCL concept index' });
  }
});

app.get('/api/roadmap', async (_req: Request, res: Response) => {
  try {
    res.json(await buildRoadmap(ROOT_DIR));
  } catch (err) {
    console.error(err);
    res.status(500).json({ error: 'Failed to load roadmap data' });
  }
});

async function startServer() {
  let viteClose: (() => Promise<void>) | null = null;

  if (!isProd) {
    const { createServer: createViteServer } = await import('vite');
    const vite = await createViteServer({
      server: {
        middlewareMode: true,
        allowedHosts: true,
        hmr: false,
        ws: false,
      },
      appType: 'spa',
    });
    viteClose = () => vite.close();
    app.use(vite.middlewares);
  } else {
    const distDir = path.join(ROOT_DIR, 'dist');
    app.use(express.static(distDir));
    app.use((req, res) => {
      if (req.path.startsWith('/api/')) {
        res.status(404).json({ error: 'API route not found' });
        return;
      }
      res.sendFile(path.join(distDir, 'index.html'));
    });
  }

  const server = app.listen(PORT, '0.0.0.0', () => {
    console.log(`Rahbar AWS Architect Console listening on http://0.0.0.0:${PORT}`);
  });

  const shutdown = async () => {
    server.close();
    if (viteClose) {
      await viteClose().catch(() => {});
    }
    process.exit(0);
  };
  process.on('SIGTERM', () => void shutdown());
  process.on('SIGINT', () => void shutdown());
}

startServer().catch((err) => {
  console.error('Failed to start server:', err);
  process.exit(1);
});
