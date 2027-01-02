# Secure AWS Landing Zone
**Multi-account AWS foundations built with Terraform, GitHub Actions OIDC, and explicit security boundaries.**

This project builds and operates the foundations of an AWS Organization as code. It separates security and workload accounts, uses short-lived CI credentials instead of stored AWS access keys, and distinguishes infrastructure review (`plan`) from deployment (`apply`). The implementation is delivered incrementally, with architecture decisions and verification evidence linked alongside the code.

**Phase 2.4: First workload: ✅ complete, 2026-12-30 (release: [v2.4.0](https://github.com/mananqayas/secure-aws-landing-zone/releases/tag/v2.4.0))**

**Phase 2.3: Guardrails: ✅ complete, 2026-11-26 (release: [v2.3.0](https://github.com/mananqayas/secure-aws-landing-zone/releases/tag/v2.3.0))**

**Phase 2.2: Network: ✅ complete, 2026-11-18 (release: [v2.2.0](https://github.com/mananqayas/secure-aws-landing-zone/releases/tag/v2.2.0))**

**Phase 2.1: Identity: ✅ complete, 2026-11-13 (release: [v2.1.0](https://github.com/mananqayas/secure-aws-landing-zone/releases/tag/v2.1.0))**

**Phase 2.0: Foundations: ✅ complete, 2026-11-10 (release: [v2.0.0](https://github.com/mananqayas/secure-aws-landing-zone/releases/tag/v2.0.0))**

**Design:**

* 📄 [ADR 0001 - delivery and identity](./docs/adr/0001-delivery-and-identity-architecture.md)
* 📄 [ADR 0002 - organization design](./docs/adr/0002-organization-design.md)
* 📄 [ADR 0003 - workforce identity and access model](./docs/adr/0003-workforce-identity-and-access-model.md)
* 📄 [ADR 0004 - network architecture](./docs/adr/0004-network-architecture.md)
* 📄 [ADR 0005 - guardrails and detective controls](./docs/adr/0005-guardrails-and-detective-controls.md)
* 📄 [ADR 0006 - first workload and data protection](./docs/adr/0006-first-workload-and-data-protection.md)

**Verification:**

* 📄 [Phase 2.4 evidence checklist](./docs/evidence/phase-2.4/)
* 📄 [Phase 2.3 evidence checklist](./docs/evidence/phase-2.3/)
* 📄 [Phase 2.2 evidence checklist](./docs/evidence/phase-2.2/)
* 📄 [Phase 2.1 evidence checklist](./docs/evidence/phase-2.1/)
* 📄 [Phase 2.0 evidence checklist](./docs/evidence/phase-2.0/)

```mermaid
flowchart TB
 subgraph CICD["GitHub Actions"]
        PR["Feature branch / pull request"]
        PLAN_WF["Terraform plan workflow"]
        MAIN["Push to main"]
        APPLY_WF["Terraform apply workflow <br>(production environment)"]
  end
 subgraph AWSORG["AWS Organization"]
        ROOT["Organization root"]
        SEC["Security OU"]
        WORK["Workloads OU"]
        SUSP["Suspended OU - empty"]
        MGMT["Management account"]
        LOG["Log Archive account"]
        AUD["Audit account"]
        DEV["Dev account"]
        PROD["Prod account"]
  end
 subgraph STATE["Management-account S3 Terraform state - SSE-KMS, versioned, private, lockfiles"]
        ORG_KEY["org/terraform.tfstate"]
        BUCKET["Remote-state bucket"]
        AUD_KEY["members/audit/terraform.tfstate"]
        LOG_KEY["members/log-archive/terraform.tfstate"]
        DEV_KEY["members/dev/terraform.tfstate"]
        PROD_KEY["members/prod/terraform.tfstate"]
  end
    ROOT --> SEC & SUSP & WORK & MGMT
    SEC --> LOG & AUD
    WORK --> DEV & PROD
    BUCKET --> ORG_KEY & LOG_KEY & AUD_KEY & DEV_KEY & PROD_KEY
    PR --> PLAN_WF
    MAIN --> APPLY_WF
    PLAN_WF -- GitHub OIDC / AWS STS --> PLAN_ROLE["Management plan-role"]
    APPLY_WF -- GitHub OIDC / AWS STS --> APPLY_ROLE["Management apply-role"]
    PLAN_ROLE -- sts:AssumeRole --> MEMBER_PLAN["Member terraform-plan roles <br> (Log Archive, Audit, Dev, Prod)"]
    APPLY_ROLE -- sts:AssumeRole --> MEMBER_APPLY["Member terraform-deploy roles <br> (Log Archive, Audit, Dev, Prod)"]
    MGMT --- BUCKET & PLAN_ROLE & APPLY_ROLE
    PLAN_ROLE -. "state access" .-> BUCKET
    APPLY_ROLE -. "state access" .-> BUCKET
```

The diagram shows deployed organization structure and implemented CI/state paths. The Phase 2.3 guardrails (the SCPs, the organization trail, Config recording and aggregation, and the conformance pack) are deployed but not drawn; see ADR-0005. The `Log Archive` and `Audit` accounts are separate account boundaries: Log Archive holds the trail, flow-log, and Config archive buckets, and Audit holds the Config aggregator and the conformance pack.

## Phase 2.0 - What was built

* **Bootstrap** - Provisioned the management-account, KMS-encrypted and versioned S3 state backend, state safeguards, GitHub OIDC provider, separate CI plan/apply roles. **[Source →](./bootstrap/main.tf)**
* **Organization** - Created three OUs (Security, Workloads, Suspended) and four member accounts (Log Archive, Audit, Dev, and Prod), with a recorded no-change Terraform plan. **[Verified PR →](https://github.com/mananqayas/secure-aws-landing-zone/pull/49)**
* **Baseline module** - Applied a reusable member-account baseline with `terraform-plan` / `terraform-deploy`, IAM permission boundaries, account-level S3 public-access blocking, and default EBS encryption. **[Source →](./modules/account-baseline/main.tf)**
* **Graduation** - Transitioned member-account Terraform roots off initial `OrganizationAccountAccessRole` bootstrapping to the routine cross-account role path ( `bootstrapping = false` ). **[Configuration](./envs/dev/terraform.tfvars)**
* **Retirement** - Verified that routine management CI plan/apply roles cannot assume a member account's `OrganizationAccountAccessRole`; this is retirement of the CI access path, **not** deletion of the AWS role. **[Negative-test run](https://github.com/mananqayas/secure-aws-landing-zone/actions/runs/42539792312)**

**Operational evidence:** **[PR #49](https://github.com/mananqayas/secure-aws-landing-zone/pull/49)** records successful organization and member-account Terraform-checks with no pending changes; the negative-test workflow checks the restricted administrator-role access path.

## Where to look

| Area | Source |
| ------ | ---- |
| Bootstrap, state security, OIDC identities | **[`bootstrap/main.tf`](./bootstrap/main.tf)** |
| OU and account definitions | **[`envs/organization/main.tf`](./envs/organization/main.tf)** |
| Reusable member-account controls | **[`modules/account-baseline/main.tf`](./modules/account-baseline/main.tf)** |
| CI plan and deploy | **[`terraform-plan.yml`](.github/workflows/terraform-plan.yml) /  [`terraform-apply.yml`](.github/workflows/terraform-apply.yml)** |
| Workforce identity (groups, permission sets, assignments) | **[`envs/identity`](./envs/identity/)** |
| Workload networking (VPC, NACLs, NAT flag, endpoints, flow logs) | **[`modules/vpc/main.tf`](./modules/vpc/main.tf)** / **[`envs/dev`](./envs/dev/)** / **[`envs/prod`](./envs/prod/)** |
| Organization guardrails (SCPs, region confinement, logging protection) | **[`envs/organization/scp.tf`](./envs/organization/slr-for-config-conforms.tf)** |
| Config recording, aggregation, and the conformance pack | **[`modules/config-recorder/main.tf`](./modules/config-recorder/main.tf)** / **[`envs/audit/org-config.tf`](./envs/audit/org-config.tf)** / **[`envs/audit/org-conformance-pack.tf`](./envs/audit/org-config.tf)**|
| Architecture decisions and test evidence | **[`ADR-0001`](./docs/adr/0001-delivery-and-identity-architecture.md) / [`ADR-0002`](./docs/adr/0002-organization-design.md) / [`ADR-0003`](./docs/adr/0003-workforce-identity-and-access-model.md) / [`ADR-0004`](./docs/adr/0004-network-architecture.md) / [`ADR-0005`](./docs/adr/0005-guardrails-and-detective-controls.md) / [`Phase 2.0 checklist`](./docs/evidence/phase-2.0/README.md) / [`Phase 2.1 checklist`](./docs/evidence/phase-2.1/README.md) / [`Phase 2.2 checklist`](./docs/evidence/phase-2.2/README.md)** / [`Phase 2.3 checklist`](./docs/evidence/phase-2.3/) |

## Phase 2.1 - What was built

* **Identity root** - A dedicated `envs/identity` root manages IAM Identity Center as code, with its own state key and CI job. **[Source →](./envs/identity/)**
* **Permission sets** - Three sets with deliberate session lengths: PlatformAdmins (AdministratorAccess, 1h), Developers (PowerUserAccess, 4h), ReadOnlyAuditors (ReadOnlyAccess, 1h). **[Source →](./envs/identity/permission-sets.tf)**
* **Group-only assignments** - 11 assignments across all five accounts, every one granted to a group, never a user; Developers are scoped to the Dev account only. The full enumeration is committed as evidence. **[Assignments →](./envs/identity/assignment.tf)**
* **Provisioning split** - Member-account SSO roles are provisioned by the AWS SSO service-linked role; in the management account, provisioning runs on the caller's credentials, so the apply role carries as path-fences grant for `role/aws-reserved/sso.amazonaws.com/*` only. **[ADR-0003](./docs/adr/0003-workforce-identity-and-access-model.md)**
* **Break-glass** - The management root with MFA is held outside Identity Center as the documented emergency path, and its sign-in is tested. **[Procedure →](./docs/break-glass-access.md)**

**Operational evidence:** **PRs #57-#63** built and documented the phase; credential reports for all five accounts show zero IAM users and zero static access keys, and the committed assignment enumeration matches the Terraform matrix row for row (11 populated, 4 empty by design). **[Phase 2.1 checklist](./docs/evidence/phase-2.1/README.md)**

## Phase 2.2 - What was built

* **VPC module** - A reusable `modules/vpc` builds the complete network: VPC, internet gateway, public and private subnets across three availability zones, per-zone route tables, custom per-tier NACLs, and VPC flow logs. Dev and Prod are two instantiations of it; only the CIDR, NACL rule sets, and NAT flag differ. **[Source →](./modules/vpc/main.tf)**
* **Address plan and scope** - Dev is `10.0.0.0/16`, Prod is `10.1.0.0/16`; the management, Log Archive, and Audit accounts have no VPCs. The main route table carries only the local route, so a subnet without an explicit association fails closed. **[ADR-0004](./docs/adr/0004-network-architecture.md)**
* **NAT behind a flag** - NAT gateways, Elastic IPs, and the private default routes exist only while `enable_nat_gateway` is on; the flag rests off in both environments, because an always-on egress path bills hourly and stands open by default. It was proven functionally in Prod in both directions: egress answered with a NAT Elastic IP while on, and the same request timed out once the flag was returned to off. **[Configuration](./envs/prod/main.tf)**
* **Gateway endpoints** - S3 and DynamoDB gateway endpoints are associated with every route table, public and private, so storage traffic never needs the internet path in either flag state. Interface endpoints and endpoint policies are deferred to the first workload. **[Source →](./modules/vpc/main.tf)**
* **Default-deny interior** - The VPC default security group is emptied under module management, and each tier has a custom stateless NACL; the public tier denies RDP (3389) ahead of its ephemeral-range allow. Gate tests in Dev: home SSH accepted, 3389 rejected at the NACL, and public-to-private SSH rejected at the private instance's emptied default security group. **[Phase 2.2 checklist](./docs/evidence/phase-2.2/README.md)**
* **Centralized flow logs** - Both VPCs log all traffic at 60-second aggregation to a single bucket in the Log Archive account, which the workload accounts cannot modify or delete; writes are fenced by `aws:SourceAccount` to the two workload accounts, with Glacier transition at 90 days and expiry at 365. **[Source →](./envs/log-archive/log-archive-s3-bucket.tf)**


**Operational evidence:** the delivered flow logs are themselves the record - the gate tests' REJECT entries and matched ACCEPT/REJECT pair, and the Prod NAT traversal with its negative control, are committed as evidence. **[Phase 2.2 checklist](./docs/evidence/phase-2.2/README.md)**

## Phase 2.3 - What was built
* **Service control policies** - Six SCPs defined as resources in the organization root: DenyLeaveOrganization, RegionAllowList (ca-central-1 only, with NotAction carve-outs for global services), RequireEncrytion (EBS and RDS), ProtectLogging, and DenyRootInMembers on the workload accounts, plus SuspendedDenyAll on the Suspended OU. ProtectLogging denies stopping or deleting the trail and the Config recorders, so a future Terraform destroy of a recorder is refused by the policy itself, by design. **[Source →](./envs/organization/scp.tf)**
* **Organization CloudTrail** - One trail, `org-trail`: organization trail, multi-region, global service events on, log file validation on, management events read/write, data events off. It delivers to a dedicated bucket in the Log Archive account (SSE-S3, public access block, Glacier at 90 days, expiry at 365), under the organization path `AWSLogs/<org-id>/<account-id>`, with delivered objects verified for all five accounts. **[Source →](./envs/organization/org-cloudtrail.tf)** / **[Bucket →](./envs/log-archive/cloudtrail-s3-bucket.tf)**
* **Config recording in every account** - A reusable `modules/config-recorder` (Terraform-managed service-linked role, all supported resource types, global resource types included) is instantiated in all five accounts, delivering configuration history to a central bucket in the Log Archive account. **[Source →](./envs/log-archive/config-bucket.tf)**
* **Delegated administration and aggregation** - The Audit account is the delegated administrator for both Config principals (aggregation and multi-account setup), and the organization aggregator `org-config-aggregator` runs there on a dedicated role with AWSConfigRoleForOrganizations; the Config service-linked role cannot serve as the aggregator's role because it lacks the Organizations permissions aggregation needs. **[Source →](./envs/audit/org-config.tf)** / **[Registration →](./envs/organization/config-delegated-administrator.tf)**
* **Conformance pack** - One organization pack, `landing-zone-baseline`, deploys six AWS managed rules (CLOUD_TRAIL_ENABLED, VPC_FLOW_LOGS_ENABLED, ENCRYPTED_VOLUMES, S3_ACCOUNT_LEVEL_PUBLIC_ACCESS_BLOCKS, ROOT_ACCOUNT_MFA_ENABLED, INCOMING_SSH_DISABLED) into all five accounts from a staging bucket in Audit. Deployment reached CREATE_SUCCESSFUL/UPDATE_SUCCESSFUL in every account, after the management account's deployment service-linked roles were created explicitly: a delegated administrator's deployments do not create them automatically. **[Source →](./envs/audit/org-conformance-pack.tf)** / **[Management SLRs →](./envs/organization/slr-for-config-conforms.tf)**

**Operational evidence:** the SCP negative-test battery ran live in Dev (leave-organization denied, cross-region calls denied, unencrypted volume creation denied, recorder stop denied); the pack's per-account deployment status and the organization-wide compliance output are committed. The baseline's first picture: CloudTrailEnabled and IncomingSSHDisabled compliant in all five accounts, and two findings recorded with dispositions in ADR-0005, VPCFlowLogsEnabled noncompliant on the default VPC in every account, and RootAccountMFAEnabled reporting in the management account but recording no result against the member accounts' dormant root users, with DenyRootInMembers as the compensating control. **[Phase 2.3 checklist](./docs/evidence/phase-2.3/README.md)**

## Phase 2.4 - What was built
The landing zone's first real workload, one module instantiated in Dev and promoted to Prod: an application load balancer in public subnets, one EC2 instance in a private subnet running a hand-written Python standard-library HTTP service under systemd, and RDS PostgreSQL in private subnets. NAT gateways rest off, so the instance boots and operates with zero internet egress.

* **Customer-managed keys** - One CMK per environment through `modules/kms-key`, automatic rotation on, key policy built from the caller identity: root delegation, deploy-role administration, a use statement, and a grant statement fenced by `kms:GrantIsForAWSResource`. RDS storage and the instance root volume are encrypted under the environment key, verified from describe output naming the Key ID, and cross-environment denial was verified live: the Prod session describing the Dev key is denied. **[Source →](./modules/kms-key/main.tf)**
* **Database credential** - `manage_master_user_password = true`: RDS owns the secret in Secrets Manager and Terraform receives only the ARN, so the password never enters code, variables, state, or user data, and rotation produces no plan diff. The instance role holds exactly one permission, GetSecretValue on the one secret, reached through a Secrets Manager interface endpoint whose policy allows only that role to read that secret. The service fetches it with a hand-rolled standard-library SigV4-signed request, credentials from IMDSv2, and heals itself through rotation: on an authentication failure it re-fetches, rebuilds its pool, and retries, while the health endpoint touches nothing so the load balancer stays green. **[Source →](./modules/workload/rds.tf)** / **[Endpoint →](./modules/workload/secrets-interface-endpoint.tf)**
* **Private access and egress discipline** - EC2 Instance Connect Endpoint is the standing operator path: no bastion, no inbound rules, no hand-managed keys. The instance's only egress is the security-group chain (5432 to RDS, 443 to the Secrets Manager endpoint, 443 to the S3 prefix list, DNS to the resolver), and the S3 gateway endpoint policy scoped to the Amazon Linux 2023 repository bucket read from the instance's own repository configuration, so dnf installs at boot with NAT off and every other bucket is denied. **[Source →](./modules/workload/eice.tf)** / **[Source →](./modules/vpc/main.tf)**
* **Backup proven by restore** - AWS Backup with a CMK-encrypted vault, daily plan, and selection covering the database, under a dedicated backup role. The gate was restoration, not job completion: in Dev and again in Prod, an on-demand backup was restored beside the original, verified encrypted under the environment CMK and not publicly accessible, its rows compared against the live instance role currently cannot read the restored instance's different secret; **[Source →](./modules/workload/backup.tf)**
* **Prod promotion and the subnet lesson** - Prod differs only by explicit variables; deletion protection, final snapshot kept, longer retention, service-linked grants through Prod's own bootstrap window. Promotion caught a defect from Phase 2.2: the VPC module named subnets after availability zones it never placed them in, because the subnet resources set no `availability_zone` argument and AWS placed them arbitrarily. Dev got lucky, Prod stacked two public subnets in one AZ, and the load balancer was the first consumer that verified placement instead of trusting tags. Fixed by pinning placement to the same value that names the subnet. A tag is a claim, an argument is a fact. **[ADR-0006 →](./docs/adr/0006-first-workload-and-data-protection.md)**
* **Operational evidence:** POST and GET through the ALB against live rows in both environments, stop-instances 503 and recovery, RDS and EBS encryption captures naming CMKs, rotation setup and secret-scope denial, backup and restore job outputs with row verification, and repeated teardown and clean re-phase: default VPCs deleted in all five accounts, VPCFlowLogsEnabled noncompliance from five accounts to zero. **[Phase 2.4 checklist](./docs/evidence/phase-2.4/)**
