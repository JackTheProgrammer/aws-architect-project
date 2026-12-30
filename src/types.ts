export interface TaskSummary {
  id: string;
  track: 'track-1' | 'track-2';
  title: string;
  status: 'verified' | 'partial' | 'documented';
  note?: string;
  evidenceCount: number;
  hasDiagram: boolean;
  diagramPath?: string;
  designPath?: string;
}

export interface OverviewData {
  projectName: string;
  accountId: string;
  region: string;
  vpcId: string;
  vpcCidr: string;
  ipv6Cidr: string;
  stats: {
    totalRepoFiles: number;
    populatedFiles: number;
    terraformModules: number;
    terraformEnvironments: number;
    mermaidDiagrams: number;
    iamMatrixPassed: number;
    iamMatrixTotal: number;
    workloadTestsPassed: number;
    workloadTestsTotal: number;
    abacTestsPassed: number;
    abacTestsTotal: number;
    incidentsFixed: number;
    subnetsCount: number;
    azCount: number;
  };
  tasks: TaskSummary[];
}

export interface I2MatrixRow {
  role: string;
  action: string;
  env: string;
  decision: string;
  result: string;
}

export interface I3MatrixRow {
  workload: string;
  test: string;
  prefix: string;
  decision: string;
  result: string;
}

export interface I5MatrixRow {
  scenario: string;
  principal: string;
  action: string;
  decision: string;
  result: string;
}

export interface CredentialUserRow {
  user: string;
  arn: string;
  created: string;
  passwordEnabled: boolean;
  mfaActive: boolean;
  accessKey1Active: boolean;
  accessKey1LastUsedService: string;
}

export interface IncidentRow {
  id: string;
  title: string;
  broken: string;
  fixed: string;
}

export interface IamData {
  i2Matrix: I2MatrixRow[];
  i2Deviations: string[];
  i2Roles: string[];
  i3Matrix: I3MatrixRow[];
  i5Matrix: I5MatrixRow[];
  i7Users: CredentialUserRow[];
  i7DiffPatch: string;
  i7BeforeJson: string;
  i7AfterJson: string;
  i7OffboardingProof: string;
  i8Incidents: IncidentRow[];
}

export interface SubnetInfo {
  az: string;
  availableIps: number;
  cidr: string;
  name: string;
  publicIp: boolean;
  tier: string;
}

export interface SecurityGroupRule {
  from: number;
  to: number;
  proto: string;
  sourceSg: string | null;
  sourceCidr: string | null;
}

export interface SecurityGroupInfo {
  name: string;
  id: string;
  ingress: SecurityGroupRule[];
}

export interface RouteEntry {
  ipv4Dest: string;
  ipv6Dest: string;
  prefixList: string;
  state: string;
  target: string;
}

export interface RouteTableInfo {
  id: string;
  label: string;
  routes: RouteEntry[];
}

export interface NaclRule {
  rule: number;
  direction: 'Ingress' | 'Egress';
  action: string;
  cidr: string;
  proto: string;
  ports: string;
}

export interface NetworkingData {
  vpcId: string;
  vpcCidr: string;
  ipv6Cidr: string;
  igwId: string;
  natId: string;
  natPublicIp: string;
  natPrivateIp: string;
  natSubnetId: string;
  eigwId: string;
  s3EndpointId: string;
  s3EndpointService: string;
  flowLogId: string;
  flowLogDestination: string;
  flowLogStatus: string;
  bpaMode: string;
  bpaExclusionId: string;
  bpaExclusionMode: string;
  bpaExclusionReason: string;
  sshPort22Rules: number;
  subnets: SubnetInfo[];
  securityGroups: SecurityGroupInfo[];
  routeTables: RouteTableInfo[];
  naclId: string;
  naclRules: NaclRule[];
}

export interface DiagramItem {
  id: string;
  name: string;
  title: string;
  track: 'track-1' | 'track-2';
  taskId: string;
  path: string;
  code: string;
}

export interface RepoFileEntry {
  path: string;
  name: string;
  category: string;
  size: number;
  extension: string;
  empty: boolean;
}

export interface DocItem {
  id: string;
  title: string;
  category: string;
  path: string;
  content: string;
}

export interface HclResource {
  type: string;
  name: string;
  file: string;
  line: number;
  meta: string[];
}

export interface HclVariable {
  name: string;
  type: string;
  defaultValue: string;
  description: string;
  file: string;
  line: number;
}

export interface HclOutput {
  name: string;
  value: string;
  description: string;
  file: string;
  line: number;
}

export interface HclDataSource {
  type: string;
  name: string;
  file: string;
  line: number;
}

export interface HclModuleCall {
  name: string;
  source: string;
  file: string;
  line: number;
}

export interface EvidenceLink {
  label: string;
  path: string;
  kind: 'evidence' | 'diagram' | 'doc' | 'terraform';
}

export interface TerraformUnit {
  id: string;
  name: string;
  kind: 'module' | 'environment';
  dir: string;
  status: 'implemented' | 'planned';
  files: Array<{ path: string; name: string; size: number; empty: boolean }>;
  resources: HclResource[];
  variables: HclVariable[];
  outputs: HclOutput[];
  dataSources: HclDataSource[];
  moduleCalls: HclModuleCall[];
  patterns: string[];
  linkedEvidence: EvidenceLink[];
  readmePath?: string;
}

export interface TerraformAnalysisData {
  modules: TerraformUnit[];
  environments: TerraformUnit[];
  totals: {
    resources: number;
    variables: number;
    outputs: number;
    dataSources: number;
    moduleCalls: number;
    implementedModules: number;
    plannedModules: number;
    implementedEnvs: number;
    plannedEnvs: number;
  };
}

export interface HclConceptExample {
  file: string;
  line: number;
  snippet: string;
}

export interface HclConcept {
  id: string;
  category: string;
  title: string;
  keyword: string;
  summary: string;
  takeaway: string;
  occurrences: number;
  examples: HclConceptExample[];
}

export interface RoadmapGroup {
  id: string;
  title: string;
  track: string;
  status: 'complete' | 'partial' | 'planned';
  description: string;
  items: Array<{
    path: string;
    label: string;
    status: 'populated' | 'empty';
    size: number;
  }>;
}

