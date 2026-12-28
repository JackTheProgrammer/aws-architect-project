# I7 — Offboarding & Access Review Questions

1. **Why do workload roles survive contractor offboarding without disruption?**
   Workloads run under dedicated EC2 Instance Profiles (`Rahbar-I3-*-Profile`) trusting `amazonaws.com`, completely decoupled from the contractor's human IAM identity (`rahbar-contractor-01`).
2. **How do you safely shrink an overly broad IAM policy in production?**
   Analyze CloudTrail / IAM Access Analyzer last-accessed data, author a scoped policy (`Rahbar-I7-Shrunk-Reporting-LeastPrivilege`), validate via `simulate-principal-policy`, review the JSON `diff -u`, and attach the tightened policy before detaching the wildcard policy.
