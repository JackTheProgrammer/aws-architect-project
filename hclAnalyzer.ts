import fs from 'node:fs/promises';
import path from 'node:path';
import { existsSync } from 'node:fs';

interface EvidenceLink {
  label: string;
  path: string;
  kind: 'evidence' | 'diagram' | 'doc' | 'terraform';
}

const UNIT_EVIDENCE_MAP: Record<string, EvidenceLink[]> = {
  networking: [
    { label: 'N1 VPC Proof', path: 'evidence/track-2/N1/n1-vpc-verification.txt', kind: 'evidence' },
    { label: 'N2 Routes Proof', path: 'evidence/track-2/N2/n2-routes-verification.txt', kind: 'evidence' },
    { label: 'N3 NAT Proof', path: 'evidence/track-2/N3/n3-nat-verification.txt', kind: 'evidence' },
    { label: 'N4 Security Proof', path: 'evidence/track-2/N4/n4-security-verification.txt', kind: 'evidence' },
    { label: 'N5 SSM/S3 Proof', path: 'evidence/track-2/N5/n5-ssm-endpoint-verification.txt', kind: 'evidence' },
    { label: 'N6 BPA Proof', path: 'evidence/track-2/N6/n6-bpa-verification.txt', kind: 'evidence' },
    { label: 'N8 IPv6 Proof', path: 'evidence/track-2/N8/n8-ipv6-verification.txt', kind: 'evidence' },
    { label: 'N1 Diagram', path: 'diagrams/track-2-N1-vpc-layout.mmd', kind: 'diagram' },
  ],
  iam: [
    { label: 'I2 Matrix Results', path: 'evidence/track-1/I2/I2-persona-matrix-results.txt', kind: 'evidence' },
    { label: 'I2 Completion Report', path: 'evidence/track-1/I2/I2-completion-report.txt', kind: 'evidence' },
    { label: 'I2 Design Decisions', path: 'docs/track-1-I2-design-decisions.md', kind: 'doc' },
    { label: 'I2 Deviation Record', path: 'docs/track-1-I2-deviation-record.md', kind: 'doc' },
  ],
  identity: [
    { label: 'I2 Matrix Results', path: 'evidence/track-1/I2/I2-persona-matrix-results.txt', kind: 'evidence' },
    { label: 'I2 Structural Verification', path: 'evidence/track-1/I2/structural-verification.txt', kind: 'evidence' },
    { label: 'I2 Roles List', path: 'evidence/track-1/I2/rahbar-roles.txt', kind: 'evidence' },
    { label: 'I2 Deviation Record', path: 'docs/track-1-I2-deviation-record.md', kind: 'doc' },
  ],
  'workload-identity': [
    { label: 'I3 Completion Report', path: 'evidence/track-1/I3/I3-completion-report.md', kind: 'evidence' },
    { label: 'I3 S3 Access Matrix', path: 'evidence/track-1/I3/policy-access-matrix.csv', kind: 'evidence' },
    { label: 'notes-api Policy', path: 'evidence/track-1/I3/policies/Rahbar-I3-notes-api-Role.json', kind: 'evidence' },
    { label: 'I3 Diagram', path: 'diagrams/track-1-I3-workload-identity.mmd', kind: 'diagram' },
  ],
  'squad-abac': [
    { label: 'I5 ABAC Matrix', path: 'evidence/track-1/I5/abac-matrix-results.txt', kind: 'evidence' },
    { label: 'Developer Tags', path: 'evidence/track-1/I5/developer-user-tags.txt', kind: 'evidence' },
    { label: 'I5 Diagram', path: 'diagrams/track-1-I5-abac.mmd', kind: 'diagram' },
  ],
  'access-review': [
    { label: 'I7 Offboarding Proof', path: 'evidence/track-1/I7/offboarding-verification.txt', kind: 'evidence' },
    { label: 'I7 Credential Report', path: 'evidence/track-1/I7/iam-credential-report.csv', kind: 'evidence' },
    { label: 'Policy Shrink Diff', path: 'evidence/track-1/I7/policy-shrink-diff.patch', kind: 'evidence' },
    { label: 'I7 Diagram', path: 'diagrams/track-1-I7-offboarding.mmd', kind: 'diagram' },
  ],
  'iam-incidents': [
    { label: 'I8 Incident Fixes', path: 'evidence/track-1/I8/incident-fixes-verification.txt', kind: 'evidence' },
    { label: 'I8 Design Doc', path: 'tasks/track-1-iam/I8/design.md', kind: 'doc' },
    { label: 'I8 Diagram', path: 'diagrams/track-1-I8-incidents.mmd', kind: 'diagram' },
  ],
};

function extractBlockBody(lines: string[], startIdx: number): { body: string[]; endIdx: number } {
  let depth = 0;
  let started = false;
  const body: string[] = [];
  for (let i = startIdx; i < lines.length; i++) {
    const line = lines[i];
    for (let c = 0; c < line.length; c++) {
      if (line[c] === '{') {
        depth++;
        started = true;
      } else if (line[c] === '}') {
        depth--;
      }
    }
    body.push(line);
    if (started && depth <= 0) {
      return { body, endIdx: i };
    }
  }
  return { body, endIdx: Math.min(lines.length - 1, startIdx + 20) };
}

function parseTfFile(content: string, filePath: string) {
  const lines = content.split(/\r?\n/);
  const resources: Array<{ type: string; name: string; file: string; line: number; meta: string[] }> = [];
  const variables: Array<{ name: string; type: string; defaultValue: string; description: string; file: string; line: number }> = [];
  const outputs: Array<{ name: string; value: string; description: string; file: string; line: number }> = [];
  const dataSources: Array<{ type: string; name: string; file: string; line: number }> = [];
  const moduleCalls: Array<{ name: string; source: string; file: string; line: number }> = [];
  const patterns = new Set<string>();

  for (let i = 0; i < lines.length; i++) {
    const trimmed = lines[i].trim();

    const resMatch = trimmed.match(/^resource\s+"([^"]+)"\s+"([^"]+)"\s*\{/);
    if (resMatch) {
      const { body } = extractBlockBody(lines, i);
      const joined = body.join('\n');
      const meta: string[] = [];
      if (/\bfor_each\s*=/.test(joined)) { meta.push('for_each'); patterns.add('for_each'); }
      if (/\bcount\s*=/.test(joined)) { meta.push('count'); patterns.add('count'); }
      if (/\bdepends_on\s*=/.test(joined)) { meta.push('depends_on'); patterns.add('depends_on'); }
      if (/\bjsonencode\s*\(/.test(joined)) { meta.push('jsonencode'); patterns.add('jsonencode'); }
      if (/\bmerge\s*\(/.test(joined)) { meta.push('merge'); patterns.add('merge'); }
      if (/\bconcat\s*\(/.test(joined)) { meta.push('concat'); patterns.add('concat'); }
      if (/\bcondition\s*\{/.test(joined) || /\bCondition\s*=/.test(joined)) { meta.push('condition'); patterns.add('condition'); }
      if (/\bdynamic\s+"/.test(joined)) { meta.push('dynamic'); patterns.add('dynamic'); }
      if (/\blifecycle\s*\{/.test(joined)) { meta.push('lifecycle'); patterns.add('lifecycle'); }
      resources.push({ type: resMatch[1], name: resMatch[2], file: filePath, line: i + 1, meta });
      continue;
    }

    const dataMatch = trimmed.match(/^data\s+"([^"]+)"\s+"([^"]+)"\s*\{/);
    if (dataMatch) {
      dataSources.push({ type: dataMatch[1], name: dataMatch[2], file: filePath, line: i + 1 });
      patterns.add('data');
      continue;
    }

    const varMatch = trimmed.match(/^variable\s+"([^"]+)"\s*\{/);
    if (varMatch) {
      const { body } = extractBlockBody(lines, i);
      const joined = body.join('\n');
      const typeMatch = joined.match(/\btype\s*=\s*(.+)/);
      const descMatch = joined.match(/\bdescription\s*=\s*"([^"]*)"/);
      const defMatch = joined.match(/\bdefault\s*=\s*(.+)/);
      variables.push({
        name: varMatch[1],
        type: typeMatch ? typeMatch[1].trim() : 'any',
        defaultValue: defMatch ? defMatch[1].trim() : '(required)',
        description: descMatch ? descMatch[1].trim() : '',
        file: filePath,
        line: i + 1,
      });
      continue;
    }

    const outMatch = trimmed.match(/^output\s+"([^"]+)"\s*\{/);
    if (outMatch) {
      const { body } = extractBlockBody(lines, i);
      const joined = body.join('\n');
      const valMatch = joined.match(/\bvalue\s*=\s*(.+)/);
      const descMatch = joined.match(/\bdescription\s*=\s*"([^"]*)"/);
      outputs.push({
        name: outMatch[1],
        value: valMatch ? valMatch[1].trim() : '',
        description: descMatch ? descMatch[1].trim() : '',
        file: filePath,
        line: i + 1,
      });
      continue;
    }

    const modMatch = trimmed.match(/^module\s+"([^"]+)"\s*\{/);
    if (modMatch) {
      const { body } = extractBlockBody(lines, i);
      const joined = body.join('\n');
      const srcMatch = joined.match(/\bsource\s*=\s*"([^"]+)"/);
      moduleCalls.push({
        name: modMatch[1],
        source: srcMatch ? srcMatch[1] : '',
        file: filePath,
        line: i + 1,
      });
      patterns.add('module');
      continue;
    }

    if (/^locals\s*\{/.test(trimmed)) patterns.add('locals');
    if (/^terraform\s*\{/.test(trimmed)) patterns.add('terraform');
    if (/^provider\s+"/.test(trimmed)) patterns.add('provider');
  }

  return { resources, variables, outputs, dataSources, moduleCalls, patterns: Array.from(patterns) };
}

async function analyzeUnits(rootDir: string, baseFolder: 'modules' | 'environments') {
  const basePath = path.join(rootDir, baseFolder);
  if (!existsSync(basePath)) return [];
  const entries = await fs.readdir(basePath, { withFileTypes: true });
  const dirs = entries.filter((e) => e.isDirectory()).sort((a, b) => a.name.localeCompare(b.name));

  const units = [];
  for (const dir of dirs) {
    const dirAbs = path.join(basePath, dir.name);
    const dirRel = `${baseFolder}/${dir.name}`;
    const childEntries = await fs.readdir(dirAbs, { withFileTypes: true });
    const files: Array<{ path: string; name: string; size: number; empty: boolean }> = [];
    const resources: Array<{ type: string; name: string; file: string; line: number; meta: string[] }> = [];
    const variables: Array<{ name: string; type: string; defaultValue: string; description: string; file: string; line: number }> = [];
    const outputs: Array<{ name: string; value: string; description: string; file: string; line: number }> = [];
    const dataSources: Array<{ type: string; name: string; file: string; line: number }> = [];
    const moduleCalls: Array<{ name: string; source: string; file: string; line: number }> = [];
    const patternSet = new Set<string>();
    let readmePath: string | undefined;

    for (const child of childEntries) {
      if (!child.isFile()) continue;
      const rel = `${dirRel}/${child.name}`;
      const stat = await fs.stat(path.join(dirAbs, child.name));
      files.push({ path: rel, name: child.name, size: stat.size, empty: stat.size === 0 });
      if (child.name.toLowerCase() === 'readme.md' && stat.size > 0) {
        readmePath = rel;
      }
      if (child.name.endsWith('.tf') && stat.size > 0) {
        const content = await fs.readFile(path.join(dirAbs, child.name), 'utf-8');
        const parsed = parseTfFile(content, rel);
        resources.push(...parsed.resources);
        variables.push(...parsed.variables);
        outputs.push(...parsed.outputs);
        dataSources.push(...parsed.dataSources);
        moduleCalls.push(...parsed.moduleCalls);
        parsed.patterns.forEach((p) => patternSet.add(p));
      }
    }

    const hasPopulatedTf = files.some((f) => f.name.endsWith('.tf') && !f.empty);
    files.sort((a, b) => a.name.localeCompare(b.name));

    units.push({
      id: `${baseFolder}-${dir.name}`,
      name: dir.name,
      kind: baseFolder === 'modules' ? ('module' as const) : ('environment' as const),
      dir: dirRel,
      status: hasPopulatedTf ? ('implemented' as const) : ('planned' as const),
      files,
      resources,
      variables,
      outputs,
      dataSources,
      moduleCalls,
      patterns: Array.from(patternSet).sort(),
      linkedEvidence: UNIT_EVIDENCE_MAP[dir.name] || [],
      readmePath,
    });
  }

  units.sort((a, b) => {
    if (a.status !== b.status) return a.status === 'implemented' ? -1 : 1;
    return a.name.localeCompare(b.name);
  });

  return units;
}

export async function analyzeTerraform(rootDir: string) {
  const [modules, environments] = await Promise.all([
    analyzeUnits(rootDir, 'modules'),
    analyzeUnits(rootDir, 'environments'),
  ]);
  const all = [...modules, ...environments];
  return {
    modules,
    environments,
    totals: {
      resources: all.reduce((s, u) => s + u.resources.length, 0),
      variables: all.reduce((s, u) => s + u.variables.length, 0),
      outputs: all.reduce((s, u) => s + u.outputs.length, 0),
      dataSources: all.reduce((s, u) => s + u.dataSources.length, 0),
      moduleCalls: all.reduce((s, u) => s + u.moduleCalls.length, 0),
      implementedModules: modules.filter((m) => m.status === 'implemented').length,
      plannedModules: modules.filter((m) => m.status === 'planned').length,
      implementedEnvs: environments.filter((e) => e.status === 'implemented').length,
      plannedEnvs: environments.filter((e) => e.status === 'planned').length,
    },
  };
}

async function collectTfFiles(rootDir: string): Promise<Array<{ rel: string; content: string }>> {
  const out: Array<{ rel: string; content: string }> = [];
  for (const base of ['modules', 'environments']) {
    const baseAbs = path.join(rootDir, base);
    if (!existsSync(baseAbs)) continue;
    const dirs = await fs.readdir(baseAbs, { withFileTypes: true });
    for (const d of dirs) {
      if (!d.isDirectory()) continue;
      const subAbs = path.join(baseAbs, d.name);
      const files = await fs.readdir(subAbs, { withFileTypes: true });
      for (const f of files) {
        if (!f.isFile() || !f.name.endsWith('.tf')) continue;
        const abs = path.join(subAbs, f.name);
        const stat = await fs.stat(abs);
        if (stat.size === 0) continue;
        const content = await fs.readFile(abs, 'utf-8');
        out.push({ rel: `${base}/${d.name}/${f.name}`, content });
      }
    }
  }
  return out;
}

function findMatches(
  tfFiles: Array<{ rel: string; content: string }>,
  regex: RegExp,
  snippetLines = 9,
  maxExamples = 3,
): { count: number; examples: Array<{ file: string; line: number; snippet: string }> } {
  let count = 0;
  const examples: Array<{ file: string; line: number; snippet: string }> = [];
  const usedFiles = new Set<string>();

  for (const f of tfFiles) {
    const lines = f.content.split(/\r?\n/);
    for (let i = 0; i < lines.length; i++) {
      if (regex.test(lines[i])) {
        count++;
        if (examples.length < maxExamples && !usedFiles.has(f.rel)) {
          usedFiles.add(f.rel);
          const start = Math.max(0, i);
          const end = Math.min(lines.length, i + snippetLines);
          examples.push({
            file: f.rel,
            line: i + 1,
            snippet: lines.slice(start, end).join('\n'),
          });
        }
      }
    }
  }
  return { count, examples };
}

export async function buildHclConcepts(rootDir: string) {
  const tfFiles = await collectTfFiles(rootDir);

  const specs = [
    {
      id: 'resource',
      category: 'Core Blocks',
      title: 'Resource Blocks',
      keyword: 'resource "<type>" "<local_name>"',
      summary: 'Declares real AWS infrastructure objects managed by Terraform state — VPCs, subnets, IAM roles, S3 buckets, security groups, and routes.',
      takeaway: 'Keep local names descriptive and lowercase with underscores; reference attributes via `<type>.<name>.id` or `.arn` to build implicit dependency graphs.',
      regex: /^resource\s+"[^"]+"\s+"[^"]+"\s*\{/,
      lines: 11,
    },
    {
      id: 'data',
      category: 'Core Blocks',
      title: 'Data Sources',
      keyword: 'data "<type>" "<name>"',
      summary: 'Reads information from AWS without creating or managing the resource — such as the current region, caller account ID, or existing IAM policies.',
      takeaway: 'Use `data "aws_region"` and `data "aws_caller_identity"` instead of hardcoding region names or account IDs inside ARNs and endpoint services.',
      regex: /^data\s+"[^"]+"\s+"[^"]+"\s*\{/,
      lines: 6,
    },
    {
      id: 'locals',
      category: 'Core Blocks',
      title: 'Local Values',
      keyword: 'locals { ... }',
      summary: 'Defines reusable named expressions within a single module — ideal for workload matrices, computed prefixes, or shared tag maps.',
      takeaway: 'In `modules/workload-identity`, `locals` drives `for_each` to generate three least-privilege IAM roles, instance profiles, and S3 policies from one map.',
      regex: /^locals\s*\{/,
      lines: 16,
    },
    {
      id: 'variable',
      category: 'Inputs & Outputs',
      title: 'Input Variables',
      keyword: 'variable "<name>"',
      summary: 'Parameterizes reusable modules so the same HCL code can configure different CIDR blocks, environments, AZs, and tag sets.',
      takeaway: 'Always include `type` constraints and `description` strings; omit `default` only for values that callers must explicitly provide.',
      regex: /^variable\s+"[^"]+"\s*\{/,
      lines: 6,
    },
    {
      id: 'output',
      category: 'Inputs & Outputs',
      title: 'Output Values',
      keyword: 'output "<name>"',
      summary: 'Exposes computed IDs, ARNs, IPs, and maps from modules to root environments and `terraform output` evidence scripts.',
      takeaway: 'Use `for` expressions inside outputs (like `workload_roles`) to return clean maps keyed by resource name instead of raw index lists.',
      regex: /^output\s+"[^"]+"\s*\{/,
      lines: 6,
    },
    {
      id: 'module',
      category: 'Module Composition',
      title: 'Module Calls',
      keyword: 'module "<name>" { source = "..." }',
      summary: 'Environments invoke reusable modules using relative paths (`../../modules/...`), passing inputs and surfacing outputs cleanly.',
      takeaway: 'Separating `modules/` (logic) from `environments/` (state & inputs) prevents copy-pasting architecture across dev, staging, and prod.',
      regex: /^module\s+"[^"]+"\s*\{/,
      lines: 10,
    },
    {
      id: 'count',
      category: 'Meta-Arguments',
      title: 'count & count.index',
      keyword: 'count = N',
      summary: 'Creates multiple identical resources from a single block using numeric indexes (`0..N-1`), used here to create 3 subnets per tier across 3 AZs.',
      takeaway: 'Prefer `count` for fixed positional lists (like 3 AZs); prefer `for_each` when items have stable string keys so removals do not shift indexes.',
      regex: /^\s*count\s*=/,
      lines: 10,
    },
    {
      id: 'for_each',
      category: 'Meta-Arguments',
      title: 'for_each & each.value',
      keyword: 'for_each = local.workloads',
      summary: 'Iterates over a map or set so every generated resource has a stable state key (e.g., `["notes-api"]`, `["tasks-api"]`).',
      takeaway: 'Deleting one key from `for_each` destroys only that resource without shifting or recreating sibling IAM roles or policies.',
      regex: /^\s*for_each\s*=/,
      lines: 10,
    },
    {
      id: 'depends_on',
      category: 'Meta-Arguments',
      title: 'Explicit depends_on',
      keyword: 'depends_on = [...]',
      summary: 'Forces creation order when AWS has a hidden dependency not captured by attribute references — such as NAT Gateway requiring an IGW attachment first.',
      takeaway: 'Use `depends_on` sparingly and document why; Terraform already infers most dependencies automatically from attribute interpolation.',
      regex: /^\s*depends_on\s*=/,
      lines: 4,
    },
    {
      id: 'jsonencode',
      category: 'Expressions & Policies',
      title: 'jsonencode() IAM Policies',
      keyword: 'jsonencode({ Version = "2012-10-17", ... })',
      summary: 'Author IAM trust and permission policies using native HCL maps/lists compiled to valid JSON at plan time with syntax validation.',
      takeaway: 'Pair `jsonencode()` with `concat()` and ternary conditions (`len > 0 ? [...] : []`) to keep least-privilege S3 policies DRY and error-free.',
      regex: /\bjsonencode\s*\(/,
      lines: 14,
    },
    {
      id: 'merge',
      category: 'Expressions & Policies',
      title: 'merge() Tag Strategy',
      keyword: 'tags = merge(var.tags, { Name = "..." })',
      summary: 'Combines baseline governance tags (`Project`, `Environment`, `ManagedBy`) with per-resource overrides like `Name` and `Tier`.',
      takeaway: 'Consistent `merge()` tagging powers ABAC policies, cost allocation, and reliable AWS CLI audit queries.',
      regex: /\bmerge\s*\(\s*var\.tags/,
      lines: 5,
    },
    {
      id: 'terraform_provider',
      category: 'Providers & Versions',
      title: 'terraform & provider Blocks',
      keyword: 'terraform { required_providers { ... } }',
      summary: 'Pins Terraform CLI and AWS provider versions plus default tags so every environment applies deterministically.',
      takeaway: 'Commit `.terraform.lock.hcl` alongside `versions.tf` to guarantee identical provider binaries across machines and CI.',
      regex: /^(terraform|provider)\s*("|\{)/,
      lines: 10,
    },
  ];

  return specs.map((spec) => {
    const { count, examples } = findMatches(tfFiles, spec.regex, spec.lines, 3);
    return {
      id: spec.id,
      category: spec.category,
      title: spec.title,
      keyword: spec.keyword,
      summary: spec.summary,
      takeaway: spec.takeaway,
      occurrences: count,
      examples,
    };
  });
}

export async function buildRoadmap(rootDir: string) {
  const checkFiles = async (relPaths: string[]) => {
    const items = [];
    for (const rel of relPaths) {
      const abs = path.join(rootDir, rel);
      let size = 0;
      if (existsSync(abs)) {
        const stat = await fs.stat(abs);
        size = stat.isFile() ? stat.size : 0;
      }
      items.push({
        path: rel,
        label: rel.split('/').slice(-2).join('/'),
        status: size > 0 ? ('populated' as const) : ('empty' as const),
        size,
      });
    }
    return items;
  };

  const track3Modules = await checkFiles([
    'modules/compute/main.tf',
    'modules/autoscaling/main.tf',
    'modules/load-balancing/main.tf',
    'modules/storage/main.tf',
    'modules/backup/main.tf',
  ]);

  const plannedEnvs = await checkFiles([
    'environments/dev/main.tf',
    'environments/staging/main.tf',
    'environments/prod/main.tf',
    'environments/disaster-recovery/main.tf',
  ]);

  const docsAndDiagrams = await checkFiles([
    'docs/architecture-design.md',
    'docs/business-requirements.md',
    'docs/cost-estimation.md',
    'docs/ip-address-plan.md',
    'docs/teardown-checklist.md',
    'docs/traceability-matrix.md',
    'diagrams/complete-architecture.drawio',
    'diagrams/compute-architecture.drawio',
    'diagrams/iam-access-model.drawio',
    'diagrams/network-architecture.drawio',
    'tasks/track-3-compute/design-questions.md',
  ]);

  const rootPlaceholders = await checkFiles([
    'README.md',
    'main.tf',
    'variables.tf',
    'outputs.tf',
    'providers.tf',
    'versions.tf',
    'terraform.tfvars.example',
  ]);

  const iamStatus = await checkFiles([
    'modules/iam/main.tf',
    'modules/workload-identity/main.tf',
    'modules/squad-abac/main.tf',
    'modules/access-review/main.tf',
    'modules/iam-incidents/main.tf',
    'environments/identity/main.tf',
  ]);

  const netStatus = await checkFiles([
    'modules/networking/main.tf',
    'modules/networking/routes.tf',
    'modules/networking/nat.tf',
    'modules/networking/security.tf',
    'modules/networking/endpoints.tf',
    'modules/networking/block_public_access.tf',
    'modules/networking/ipv6.tf',
    'environments/networking/main.tf',
  ]);

  return [
    {
      id: 'track-1',
      title: 'Track 1 — IAM & Access Control (I1–I8)',
      track: 'Track 1',
      status: 'partial' as const,
      description: 'Core RBAC, workload identity, ABAC, offboarding, and incident fixes are implemented and verified. I2 MFA enrollment and Identity Center remain documented lab deviations.',
      items: iamStatus,
    },
    {
      id: 'track-2',
      title: 'Track 2 — VPC Networking & Perimeter (N1–N8)',
      track: 'Track 2',
      status: 'complete' as const,
      description: 'All 9 subnets across 3 AZs, route tables, NAT Gateway, chained SGs, DB NACL, Flow Logs, SSM/S3 Endpoint, VPC Block Public Access, and dual-stack IPv6 are implemented.',
      items: netStatus,
    },
    {
      id: 'track-3-modules',
      title: 'Track 3 — Compute, Scaling & Backup Modules',
      track: 'Track 3 (Planned)',
      status: 'planned' as const,
      description: 'Scaffolded Terraform module folders waiting for EC2 launch templates, ASG policies, ALB listeners, storage, and AWS Backup HCL.',
      items: track3Modules,
    },
    {
      id: 'planned-envs',
      title: 'Lifecycle Environments (dev / staging / prod / DR)',
      track: 'Environments (Planned)',
      status: 'planned' as const,
      description: 'Empty environment directories prepared for future multi-stage Terraform state promotion and disaster recovery.',
      items: plannedEnvs,
    },
    {
      id: 'docs-drawio',
      title: 'Architecture Docs, Draw.io & Root Scaffold',
      track: 'Documentation',
      status: 'planned' as const,
      description: 'Placeholder Markdown docs, Draw.io diagram stubs, and empty root Terraform entry files reserved for repository completion.',
      items: [...docsAndDiagrams, ...rootPlaceholders],
    },
  ];
}
