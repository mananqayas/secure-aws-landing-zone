# Finding 1 Clousure: Default VPCs Deleted
Date: 2026-11-28

**Finding 1 (ADR-0005):** VPCFlowLogsEnabled was NON_COMPLIANT in all five accounts, one resource each: the AWS-created default VPC in ca-central1, which has no flow logs.

**Action:** Each account's default VPC was verified empty (no instances, no ENIs in use, no VPC endpoints) and deleted using a shell script over the AWS CLI: internet gateway detached and deleted, subnets deleted, then the VPC deleted, which removes the main route table, the default NACL, and the default security group with it.

**Result:**
* NON_COMPLIANT is now zero in all five accounts. The finding is close.
* Dev and Prod: COMPLIANT. The VPCs built by `modules/vpc` have flow logs enabled and are evaluated normally.
* Management, Log Archive, and Audit: INSUFFICIENT_DATA. These accounts contain no VPC in ca-central-1, so the rule has no resources in scope to evaluate. INSUFFICIENT here means nothing to judge, not a failure.

**Evidence:** `[default-vpc-deletion-verification.txt](./default-vpc-deletion-verification.txt)` (per-account *describe-vpcs* after deletion, empty), `[vpc-flow-logs-post-cleanup-aggregate.json](./vpc-flow-logs-post-cleanup-aggregate.json)` (aggregate query for this rule), `[vpc-flow-logs-audit-compliance-summary.json](./vpc-flow-logs-audit-compliance-summary.json)` (Audit rule rollup: zero compliant, zero noncompliant, zero total).
