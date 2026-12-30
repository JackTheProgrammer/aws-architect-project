import { ArrowRight, Globe, Lock, Network, Shield, ShieldCheck } from 'lucide-react';
import type { NetworkingData } from '../types';

export function NetworkingView({ data }: { data: NetworkingData }) {
  const azs = ['ap-southeast-2a', 'ap-southeast-2b', 'ap-southeast-2c'];
  const tiers = [
    {
      key: 'public',
      label: 'Public Tier',
      sub: 'ALB & NAT Gateway · IGW route',
      cardCls: 'border-sky-200 bg-sky-50/70 dark:border-sky-900 dark:bg-sky-950/35',
      badgeCls: 'bg-sky-100 text-sky-800 dark:bg-sky-900/60 dark:text-sky-200',
    },
    {
      key: 'private-app',
      label: 'Private App Tier',
      sub: 'EC2 / ASG · NAT + EIGW + S3 VPCE',
      cardCls: 'border-indigo-200 bg-indigo-50/70 dark:border-indigo-900 dark:bg-indigo-950/35',
      badgeCls: 'bg-indigo-100 text-indigo-800 dark:bg-indigo-900/60 dark:text-indigo-200',
    },
    {
      key: 'isolated-db',
      label: 'Isolated DB Tier',
      sub: 'RDS · Local + S3 VPCE only',
      cardCls: 'border-emerald-200 bg-emerald-50/70 dark:border-emerald-900 dark:bg-emerald-950/35',
      badgeCls: 'bg-emerald-100 text-emerald-800 dark:bg-emerald-900/60 dark:text-emerald-200',
    },
  ];

  const infraCards = [
    { label: 'VPC CIDR (IPv4)', value: data.vpcCidr, meta: data.vpcId },
    { label: 'IPv6 /56 Block', value: data.ipv6Cidr, meta: `EIGW: ${data.eigwId}` },
    { label: 'NAT Gateway (N3)', value: data.natPublicIp, meta: data.natId },
    { label: 'S3 Gateway Endpoint', value: data.s3EndpointId, meta: data.s3EndpointService },
    { label: 'VPC Flow Logs (N4)', value: data.flowLogStatus, meta: data.flowLogDestination },
    { label: 'SSH Port 22 Exposure', value: `${data.sshPort22Rules} rules`, meta: 'SSM Session Manager' },
  ];

  const sgOrder = ['rahbar-sg-alb', 'rahbar-sg-app', 'rahbar-sg-db'];
  const orderedSgs = [...data.securityGroups].sort(
    (a, b) => sgOrder.indexOf(a.name) - sgOrder.indexOf(b.name),
  );

  return (
    <div className="space-y-6">
      <div>
        <h1 className="text-xl font-bold tracking-tight text-slate-900 dark:text-white">
          Track 2 — VPC Networking & Perimeter Security
        </h1>
        <p className="text-sm text-slate-500 dark:text-slate-400">
          Live parsed state from N1–N8 Terraform verification outputs in <span className="font-mono">ap-southeast-2</span>.
        </p>
      </div>

      {/* Infra IDs grid */}
      <div className="grid grid-cols-1 gap-3 sm:grid-cols-2 lg:grid-cols-3">
        {infraCards.map((c) => (
          <div
            key={c.label}
            className="rounded-xl border border-slate-200 bg-white p-4 shadow-xs dark:border-slate-800 dark:bg-slate-900"
          >
            <div className="text-xs text-slate-500 dark:text-slate-400">{c.label}</div>
            <div className="mt-1 font-mono text-sm font-bold text-slate-900 dark:text-white break-all">{c.value}</div>
            <div className="mt-1 font-mono text-[11px] text-slate-500 dark:text-slate-400 truncate">{c.meta}</div>
          </div>
        ))}
      </div>

      {/* N1: 3-AZ × 3-Tier Subnet Topology */}
      <div className="rounded-xl border border-slate-200 bg-white shadow-xs overflow-hidden dark:border-slate-800 dark:bg-slate-900">
        <div className="flex flex-wrap items-center justify-between gap-2 border-b border-slate-200 bg-slate-50 px-5 py-3.5 dark:border-slate-800 dark:bg-slate-950/50">
          <div className="flex items-center gap-2 text-sm font-semibold text-slate-900 dark:text-white">
            <Network className="h-4 w-4 text-indigo-600 dark:text-indigo-400" />
            3-AZ Multi-Tier Subnet Topology ({data.subnets.length} Subnets)
          </div>
          <span className="font-mono text-xs text-slate-500 dark:text-slate-400">{data.vpcId} · {data.igwId}</span>
        </div>
        <div className="p-5 overflow-x-auto">
          <div className="min-w-[680px]">
            <div className="grid grid-cols-[180px_repeat(3,1fr)] gap-3 mb-3">
              <div className="text-xs font-semibold uppercase tracking-wide text-slate-400 self-end pb-1">
                Tier / Route Class
              </div>
              {azs.map((az) => (
                <div
                  key={az}
                  className="rounded-lg bg-slate-900 px-3 py-2 text-center font-mono text-xs font-semibold text-white dark:bg-slate-800"
                >
                  {az}
                </div>
              ))}
            </div>
            <div className="space-y-3">
              {tiers.map((tier) => (
                <div key={tier.key} className="grid grid-cols-[180px_repeat(3,1fr)] gap-3 items-stretch">
                  <div className="flex flex-col justify-center pr-2">
                    <div className="text-xs font-semibold text-slate-900 dark:text-white">{tier.label}</div>
                    <div className="text-[11px] text-slate-500 dark:text-slate-400 mt-0.5">{tier.sub}</div>
                  </div>
                  {azs.map((az) => {
                    const subnet = data.subnets.find((s) => s.az === az && s.tier === tier.key);
                    return (
                      <div key={`${tier.key}-${az}`} className={`rounded-lg border p-3.5 ${tier.cardCls}`}>
                        {subnet ? (
                          <>
                            <div className="flex items-center justify-between gap-2">
                              <span className="font-mono text-xs font-bold text-slate-900 dark:text-white">
                                {subnet.cidr}
                              </span>
                              <span className={`rounded px-1.5 py-0.5 text-[10px] font-medium ${tier.badgeCls}`}>
                                {subnet.publicIp ? 'Public IP' : 'Private'}
                              </span>
                            </div>
                            <div className="mt-1.5 font-mono text-[11px] text-slate-600 dark:text-slate-300 truncate">
                              {subnet.name}
                            </div>
                            <div className="mt-1 text-[11px] text-slate-500 dark:text-slate-400">
                              {subnet.availableIps} available IPs
                            </div>
                          </>
                        ) : (
                          <div className="text-xs text-slate-400">No subnet</div>
                        )}
                      </div>
                    );
                  })}
                </div>
              ))}
            </div>
          </div>
        </div>
      </div>

      {/* N4: Chained Security Groups */}
      <div className="rounded-xl border border-slate-200 bg-white shadow-xs overflow-hidden dark:border-slate-800 dark:bg-slate-900">
        <div className="flex items-center justify-between border-b border-slate-200 bg-slate-50 px-5 py-3.5 dark:border-slate-800 dark:bg-slate-950/50">
          <div className="flex items-center gap-2 text-sm font-semibold text-slate-900 dark:text-white">
            <Shield className="h-4 w-4 text-emerald-600 dark:text-emerald-400" />
            N4 Defense-in-Depth — Chained Security Groups (SG-to-SG Trust)
          </div>
          <span className="text-xs text-slate-500 dark:text-slate-400 font-mono">Zero port 22 rules</span>
        </div>
        <div className="p-5">
          <div className="flex flex-col lg:flex-row lg:items-stretch gap-3">
            <div className="flex items-center justify-center rounded-lg border border-dashed border-slate-300 bg-slate-50 px-4 py-3 text-center shrink-0 dark:border-slate-700 dark:bg-slate-950/60">
              <div>
                <Globe className="h-5 w-5 text-slate-500 dark:text-slate-400 mx-auto mb-1" />
                <div className="text-xs font-semibold text-slate-700 dark:text-slate-200">Internet</div>
                <div className="font-mono text-[11px] text-slate-500 dark:text-slate-400">0.0.0.0/0</div>
              </div>
            </div>
            {orderedSgs.map((sg) => (
              <div key={sg.id} className="flex flex-col lg:flex-row items-center gap-3 flex-1">
                <ArrowRight className="h-5 w-5 text-slate-400 shrink-0 rotate-90 lg:rotate-0" />
                <div className="w-full h-full rounded-xl border border-slate-200 bg-slate-50/70 p-4 dark:border-slate-700 dark:bg-slate-950/60">
                  <div className="font-mono text-xs font-bold text-slate-900 dark:text-white">{sg.name}</div>
                  <div className="font-mono text-[11px] text-slate-500 dark:text-slate-400 mt-0.5">{sg.id}</div>
                  <div className="mt-3 space-y-1.5">
                    {sg.ingress.map((rule, i) => (
                      <div
                        key={i}
                        className="rounded border border-slate-200 bg-white px-2.5 py-1.5 font-mono text-[11px] text-slate-700 dark:border-slate-700 dark:bg-slate-900 dark:text-slate-300"
                      >
                        <div className="font-semibold text-slate-900 dark:text-white">
                          {rule.proto.toUpperCase()} :{rule.from === rule.to ? rule.from : `${rule.from}-${rule.to}`}
                        </div>
                        <div className="text-slate-500 dark:text-slate-400">
                          from {rule.sourceSg ? rule.sourceSg : rule.sourceCidr}
                        </div>
                      </div>
                    ))}
                  </div>
                </div>
              </div>
            ))}
          </div>
        </div>
      </div>

      {/* Route Tables & Isolated DB NACL */}
      <div className="grid grid-cols-1 gap-6 xl:grid-cols-2">
        <div className="rounded-xl border border-slate-200 bg-white shadow-xs overflow-hidden dark:border-slate-800 dark:bg-slate-900">
          <div className="border-b border-slate-200 bg-slate-50 px-5 py-3.5 text-sm font-semibold text-slate-900 dark:border-slate-800 dark:bg-slate-950/50 dark:text-white">
            Tiered Route Tables (N2 · N3 · N5 · N8)
          </div>
          <div className="divide-y divide-slate-200 dark:divide-slate-800">
            {data.routeTables.map((rt) => (
              <div key={rt.id} className="p-4">
                <div className="flex items-center justify-between mb-2">
                  <span className="text-xs font-semibold text-slate-900 dark:text-white">{rt.label}</span>
                  <span className="font-mono text-[11px] text-slate-500 dark:text-slate-400">{rt.id}</span>
                </div>
                <div className="overflow-x-auto rounded-lg border border-slate-200 dark:border-slate-800">
                  <table className="min-w-full divide-y divide-slate-100 text-[11px] font-mono dark:divide-slate-800">
                    <thead className="bg-slate-50 text-slate-600 dark:bg-slate-950 dark:text-slate-400">
                      <tr>
                        <th className="px-2.5 py-1.5 text-left font-medium">IPv4 / Prefix</th>
                        <th className="px-2.5 py-1.5 text-left font-medium">IPv6</th>
                        <th className="px-2.5 py-1.5 text-left font-medium">Target</th>
                      </tr>
                    </thead>
                    <tbody className="divide-y divide-slate-100 bg-white dark:divide-slate-800 dark:bg-slate-900">
                      {rt.routes.map((r, i) => (
                        <tr key={i}>
                          <td className="px-2.5 py-1.5 text-slate-800 dark:text-slate-200">
                            {r.prefixList !== '—' ? r.prefixList : r.ipv4Dest}
                          </td>
                          <td className="px-2.5 py-1.5 text-slate-600 dark:text-slate-400">{r.ipv6Dest}</td>
                          <td className="px-2.5 py-1.5 font-semibold text-indigo-700 dark:text-indigo-400">{r.target}</td>
                        </tr>
                      ))}
                    </tbody>
                  </table>
                </div>
              </div>
            ))}
          </div>
        </div>

        <div className="space-y-6">
          <div className="rounded-xl border border-slate-200 bg-white shadow-xs overflow-hidden dark:border-slate-800 dark:bg-slate-900">
            <div className="flex items-center justify-between border-b border-slate-200 bg-slate-50 px-5 py-3.5 dark:border-slate-800 dark:bg-slate-950/50">
              <div className="flex items-center gap-2 text-sm font-semibold text-slate-900 dark:text-white">
                <Lock className="h-4 w-4 text-slate-700 dark:text-slate-300" />
                Isolated DB NACL ({data.naclId})
              </div>
              <span className="text-[11px] font-mono text-slate-500 dark:text-slate-400">Stateless</span>
            </div>
            <div className="overflow-x-auto">
              <table className="min-w-full divide-y divide-slate-200 text-xs dark:divide-slate-800">
                <thead className="bg-slate-50/70 dark:bg-slate-950">
                  <tr>
                    <th className="px-3.5 py-2 text-left font-semibold text-slate-700 dark:text-slate-300">Dir</th>
                    <th className="px-3.5 py-2 text-left font-semibold text-slate-700 dark:text-slate-300">#</th>
                    <th className="px-3.5 py-2 text-left font-semibold text-slate-700 dark:text-slate-300">Action</th>
                    <th className="px-3.5 py-2 text-left font-semibold text-slate-700 dark:text-slate-300">CIDR</th>
                    <th className="px-3.5 py-2 text-left font-semibold text-slate-700 dark:text-slate-300">Ports</th>
                  </tr>
                </thead>
                <tbody className="divide-y divide-slate-100 font-mono text-[11px] dark:divide-slate-800">
                  {data.naclRules.map((rule, i) => (
                    <tr key={i}>
                      <td className="px-3.5 py-2 text-slate-600 dark:text-slate-300">{rule.direction}</td>
                      <td className="px-3.5 py-2 text-slate-800 dark:text-slate-200">{rule.rule}</td>
                      <td className="px-3.5 py-2">
                        <span className={`rounded px-2 py-0.5 font-semibold ${
                          rule.action === 'allow'
                            ? 'bg-emerald-50 text-emerald-700 border border-emerald-200 dark:bg-emerald-950/60 dark:text-emerald-300 dark:border-emerald-800'
                            : 'bg-rose-50 text-rose-700 border border-rose-200 dark:bg-rose-950/60 dark:text-rose-300 dark:border-rose-800'
                        }`}>
                          {rule.action}
                        </span>
                      </td>
                      <td className="px-3.5 py-2 text-slate-800 dark:text-slate-200">{rule.cidr}</td>
                      <td className="px-3.5 py-2 text-slate-600 dark:text-slate-400">{rule.ports}</td>
                    </tr>
                  ))}
                </tbody>
              </table>
            </div>
          </div>

          {/* N6 Block Public Access */}
          <div className="rounded-xl border border-emerald-200 bg-emerald-50/50 p-5 shadow-xs dark:border-emerald-900 dark:bg-emerald-950/30">
            <div className="flex items-center gap-2 text-sm font-semibold text-emerald-950 dark:text-emerald-200">
              <ShieldCheck className="h-4 w-4 text-emerald-700 dark:text-emerald-400" />
              N6 — Account-Level VPC Block Public Access
            </div>
            <div className="mt-3 grid grid-cols-1 sm:grid-cols-2 gap-3 text-xs">
              <div className="rounded-lg bg-white border border-emerald-200/80 p-3 dark:bg-slate-900 dark:border-emerald-900">
                <div className="text-slate-500 dark:text-slate-400">Account Block Mode</div>
                <div className="mt-0.5 font-mono font-bold text-slate-900 dark:text-white">{data.bpaMode}</div>
              </div>
              <div className="rounded-lg bg-white border border-emerald-200/80 p-3 dark:bg-slate-900 dark:border-emerald-900">
                <div className="text-slate-500 dark:text-slate-400">VPC Exclusion Mode</div>
                <div className="mt-0.5 font-mono font-bold text-emerald-700 dark:text-emerald-400">{data.bpaExclusionMode}</div>
              </div>
            </div>
            <div className="mt-3 text-xs text-emerald-900 dark:text-emerald-200/90">
              <span className="font-mono font-semibold">{data.bpaExclusionId}:</span> {data.bpaExclusionReason}
            </div>
          </div>
        </div>
      </div>
    </div>
  );
}
