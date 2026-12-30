import type { EvidenceLink } from '../types';

const LINK_RULES: Array<{ match: RegExp; links: EvidenceLink[] }> = [
  {
    match: /(^|\/)(modules|environments)\/networking\//,
    links: [
      { label: 'N1 VPC Proof', path: 'evidence/track-2/N1/n1-vpc-verification.txt', kind: 'evidence' },
      { label: 'N2 Routes Proof', path: 'evidence/track-2/N2/n2-routes-verification.txt', kind: 'evidence' },
      { label: 'N3 NAT Proof', path: 'evidence/track-2/N3/n3-nat-verification.txt', kind: 'evidence' },
      { label: 'N4 Security Proof', path: 'evidence/track-2/N4/n4-security-verification.txt', kind: 'evidence' },
      { label: 'N5 SSM/S3 Proof', path: 'evidence/track-2/N5/n5-ssm-endpoint-verification.txt', kind: 'evidence' },
      { label: 'N6 BPA Proof', path: 'evidence/track-2/N6/n6-bpa-verification.txt', kind: 'evidence' },
      { label: 'N8 IPv6 Proof', path: 'evidence/track-2/N8/n8-ipv6-verification.txt', kind: 'evidence' },
      { label: 'N1 Diagram', path: 'diagrams/track-2-N1-vpc-layout.mmd', kind: 'diagram' },
    ],
  },
  {
    match: /(^|\/)(modules\/iam|environments\/identity)\//,
    links: [
      { label: 'I2 Matrix Results', path: 'evidence/track-1/I2/I2-persona-matrix-results.txt', kind: 'evidence' },
      { label: 'I2 Completion Report', path: 'evidence/track-1/I2/I2-completion-report.txt', kind: 'evidence' },
      { label: 'I2 Design Decisions', path: 'docs/track-1-I2-design-decisions.md', kind: 'doc' },
      { label: 'I2 Deviation Record', path: 'docs/track-1-I2-deviation-record.md', kind: 'doc' },
    ],
  },
  {
    match: /(^|\/)(modules|environments)\/workload-identity\//,
    links: [
      { label: 'I3 Completion Report', path: 'evidence/track-1/I3/I3-completion-report.md', kind: 'evidence' },
      { label: 'I3 S3 Access Matrix', path: 'evidence/track-1/I3/policy-access-matrix.csv', kind: 'evidence' },
      { label: 'notes-api Policy JSON', path: 'evidence/track-1/I3/policies/Rahbar-I3-notes-api-Role.json', kind: 'evidence' },
      { label: 'I3 Diagram', path: 'diagrams/track-1-I3-workload-identity.mmd', kind: 'diagram' },
    ],
  },
  {
    match: /(^|\/)(modules|environments)\/squad-abac\//,
    links: [
      { label: 'I5 ABAC Matrix', path: 'evidence/track-1/I5/abac-matrix-results.txt', kind: 'evidence' },
      { label: 'Developer User Tags', path: 'evidence/track-1/I5/developer-user-tags.txt', kind: 'evidence' },
      { label: 'I5 Diagram', path: 'diagrams/track-1-I5-abac.mmd', kind: 'diagram' },
    ],
  },
  {
    match: /(^|\/)(modules|environments)\/access-review\//,
    links: [
      { label: 'I7 Offboarding Proof', path: 'evidence/track-1/I7/offboarding-verification.txt', kind: 'evidence' },
      { label: 'I7 Credential Report', path: 'evidence/track-1/I7/iam-credential-report.csv', kind: 'evidence' },
      { label: 'Policy Shrink Diff', path: 'evidence/track-1/I7/policy-shrink-diff.patch', kind: 'evidence' },
      { label: 'I7 Diagram', path: 'diagrams/track-1-I7-offboarding.mmd', kind: 'diagram' },
    ],
  },
  {
    match: /(^|\/)(modules|environments)\/iam-incidents\//,
    links: [
      { label: 'I8 Incident Verification', path: 'evidence/track-1/I8/incident-fixes-verification.txt', kind: 'evidence' },
      { label: 'I8 Design Doc', path: 'tasks/track-1-iam/I8/design.md', kind: 'doc' },
      { label: 'I8 Diagram', path: 'diagrams/track-1-I8-incidents.mmd', kind: 'diagram' },
    ],
  },
  {
    match: /evidence\/track-1\/I2\//,
    links: [
      { label: 'environments/identity/main.tf', path: 'environments/identity/main.tf', kind: 'terraform' },
      { label: 'modules/iam/main.tf', path: 'modules/iam/main.tf', kind: 'terraform' },
    ],
  },
  {
    match: /evidence\/track-1\/I3\//,
    links: [
      { label: 'modules/workload-identity/main.tf', path: 'modules/workload-identity/main.tf', kind: 'terraform' },
      { label: 'I3 Diagram', path: 'diagrams/track-1-I3-workload-identity.mmd', kind: 'diagram' },
    ],
  },
  {
    match: /evidence\/track-1\/I5\//,
    links: [
      { label: 'modules/squad-abac/main.tf', path: 'modules/squad-abac/main.tf', kind: 'terraform' },
      { label: 'I5 Diagram', path: 'diagrams/track-1-I5-abac.mmd', kind: 'diagram' },
    ],
  },
  {
    match: /evidence\/track-1\/I7\//,
    links: [
      { label: 'modules/access-review/main.tf', path: 'modules/access-review/main.tf', kind: 'terraform' },
      { label: 'I7 Diagram', path: 'diagrams/track-1-I7-offboarding.mmd', kind: 'diagram' },
    ],
  },
  {
    match: /evidence\/track-1\/I8\//,
    links: [
      { label: 'modules/iam-incidents/main.tf', path: 'modules/iam-incidents/main.tf', kind: 'terraform' },
      { label: 'I8 Diagram', path: 'diagrams/track-1-I8-incidents.mmd', kind: 'diagram' },
    ],
  },
  {
    match: /evidence\/track-2\/N\d+\//,
    links: [
      { label: 'modules/networking/main.tf', path: 'modules/networking/main.tf', kind: 'terraform' },
      { label: 'modules/networking/security.tf', path: 'modules/networking/security.tf', kind: 'terraform' },
      { label: 'modules/networking/routes.tf', path: 'modules/networking/routes.tf', kind: 'terraform' },
      { label: 'modules/networking/endpoints.tf', path: 'modules/networking/endpoints.tf', kind: 'terraform' },
    ],
  },
];

export function getRelatedLinks(filePath: string): EvidenceLink[] {
  const seen = new Set<string>();
  const results: EvidenceLink[] = [];
  for (const rule of LINK_RULES) {
    if (rule.match.test(filePath)) {
      for (const link of rule.links) {
        if (link.path !== filePath && !seen.has(link.path)) {
          seen.add(link.path);
          results.push(link);
        }
      }
    }
  }
  return results;
}
