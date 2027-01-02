# ADR-0006: First Workload, Credential Handling, and Data Protection

Date: 2026-12-30

Status: Accepted

## Context

Phase 2.0 to 2.3 built the landing zone: accounts, identity, networks, guardrails, logging, and detective controls. Nothing yet ran in it. Phase 2.4 puts the first real workload through the normal CI path, which forces the decisions the earlier phases deferred: customer-managed KMS keys get real data to protect (ADR-0004 deferred CMKs for log buckets and promised them with the first workload), private instances need an operator access path, a database credential must reach an application without ever entering Terraform state, and backups must prove themselves by restoration, not by job status.

The workload is deliberately small so the platform decisions stay visible: an application load balancer in public subnets, one EC2 instance in a private subnet running a hand-written Python standard-library HTTP server under systemd, and RDS PostgreSQL in private subnets. NAT gateways rest off in both environments, so the instance boots and operates with zero internet egress. The module is instantiated in Dev first and promoted to Prod with explicit deltas.

The design must provide:

- Encryption of workload data under keys the operator controls, per environment, with revocation and audit.
- A database password that exists in exactly one place, is rotatable, and never appears in code, variables, state, or user data.
- Operator access to a private instance with no inbound ports, no bastion, and no SSH keys managed by hand.
- Package installation at boot with NAT off, without opening general egress.
- Backups whose restore path is exercised and verified against live data, in both environments.
- Repeatability: the whole workload tears down and re-deploys cleanly through CI.

## Decision

**One workload module (*modules/workload*) instantiated in Dev and Prod; one customer-managed KMS key per environment; RDS-managed master password in Secrets Manager, fetched by the service through a scoped interface endpoint with a hand-signed SigV4 request; EC2 Instance Connect Endpoint as the standing private-access pattern; the S3 gateway endpoint policy scoped to the Amazon Linux 2023 repository bucket; AWS Backup with a CMK-encrypted vault, proven by restore in both environments.**

1. Customer-managed keys
- One CMK per environment through *modules/kms-key* (Dev *alias/lz-dev-workload*, Prod *alias/lz-prod-workload*), automatic rotation on. The key policy is built from the caller identity so ARNs self-adjust per environment: root delegation (the switch that makes IAM-side grants effective on the key), key administration for the deploy role, a use statement (GenerateDataKey, GenerateDataKeyWithoutPlaintext, Decrypt, DescribeKey), and a grant statement fenced by `kms:GrantIsForAWSResource`.
- No key-policy statements exist for the plan role (refresh reads ride root delegation plus ReadOnlyAccess), the workload instance role (EBS encryption is transparent to it and the application never calls KMS), or the operator personally (PlatformAdmins rides delegation). Grants are the mechanism by which RDS and EBS use the key; the deploy role vouches at provisioning, and services hold standing grants bound by encryption context to their resource.
- Cross-environment denial was verified live: The Prod session describing the Dev key is denied, because no resource policy allows it. Per-environment keys are per-environment blast radius.

2. Database credentials
- `manage_master_user_password = true`. RDS creates and owns the secret in Secrets Manager; Terraform receives only the secret ARN. The password never enters tfvars, state, or user data, and rotation therefore produces no plan diff, ever.
- The instance role holds exactly one permission, *secretmanager:GetSecretValue* on the one secret ARN. The role wears the member permissions boundary and uses the terraform-* naming the baseline grants already scoped to; PassRole for the role is fenced to the exact role ARN and to ec2.amazonaws.com, so the deploy role cannot hand itself to an instance.
- The secret is reached through a Secrets Manager interface endpoint in the instance's subnet, private DNS on, endpoint policy allowing only the instance role to read the one secret. Identify policy and endpoint policy intersect; both must allow. The scoping was proven negatively during the restore drill: the instance role reading the restored instances's different secret is denied, while reading its own succeeds.
- The service fetches the secret at startup with a hand-rolled standard-library SigV4-signed request, credentials from IMDSv2. This is constraint-drive, not a preference: no SDK is installed, NAT is off, and the one dependency (the PostgreSQL driver) comes from the AL2023 repository through the S3 gateway endpoint. Signing by hand keeps the credential path fully visible in code the operator wrote.
- Rotation is handled by treating the in-memory password as a cache that can go stale. Postgres authenticates once at connection birth and never re-checks; rotation replaces the SCRAM verifier in the catalog and flips the secret's `AWSCURRENT` label, so failure surfaces lazily at the next new connection as `SQLSTATE 28P01`. On that error the service re-fetches credentials and secret, rebuilds its pool, and retries in a short loop with pauses, which straddles the seconds-long window where the database wants the new password and GetSecretValue still returns the old one. The health endpoint touches nothing, so the load balancer stays green through a rotation.

3. Private access
- EC2 Instance Connect Endpoint is adopted as the standing pattern for operator access to private instances, superseding the Phase 2.2 prototype deferral. No bastion, no inbound security group rules, no hand-managed SSH keys; IAM authorizes the key push and the tunnel.
- The pattern's sharp edge is recorded: the service-linked role is `AWSServiceRoleForEc2InstanceConnect`, with that exact casing, learned from the CloudTrail denial after the documented EC2 spelling failed. Service-linked role names are copied verbatim from the service's own error, never constructed by analogy.
- Host key pinning churns under this pattern because instances are replaced by design and private IPs are reused; the known-hosts warning on redeploy is expected, and the real authentication already happened at the IAM layer before SSH started.

4. Egress discipline
- NAT rests off. The instance's only egress is the security-group chain: 5432 to the RDS security group, 443 to the SecretsManager endpoint security group, 443 to the S3 managed prefix list, DNS to the VPC resolver. The ALB security group carries exactly one egress rule, 8080 to the instance, because statefulness forgives replies, not connections the load balancer itself originates. RDS has zero egress rules.
- The S3 gateway endpoint policy is scoped to the AL2023 repository bucket for the region, read from the instance's own repository configuration rather than guessed. The principal stays * and the resource does the fencing, because dnf fetches unsigned and the instance role holds no S3 permissions; the Secrets Manager endpoint can demand a signed identity because its client has one, and the S3 endpoint cannot because dnf does not. Verified as a pair: dnf installs through the fence, and any other bucket is denied.

5. Backup and restore
- AWS Backup: vault encrypted with the environment CMK, daily plan, selection covering the database, executed under a dedicated `terraform-backup` role the deploy role may pass. Service-linked role grants for Backup and Restore. Testing landed through the bootstrap window before first use, in both environments.
- The gate is restoration, not backup completion. In Dev and again in Prod, an on-demand backup was restored to a new instance beside the original, the restored instance verified encrypted under the environment CMK and not publicaly accessible, its rows compared against the live service through the load balancer, and the restored instance then deleted. A backup that has never been restored is a hypothesis.
- The restored instance receives its own managed secret. The workload role correctly cannot read it; verification uses operator credentials, and if a restore ever became the real database, the role policy would be pointed at the new secret ARN through terraform. The policy follows the database; it never widens to cover both.

6. Environment deltas and naming
- Prod differs from Dev only by explicit variables; deletion protection on, final snapshot kept with a static identifier, longer backup retention, and the service-linked-role flag landed through Prod's own bootstrap window. Deletion protection makes Prod teardown a two-step act by design: protection off and applied first, destroy second.
- Environment identity is an `env_name` variable with no default, interpolated into resource names. A boolean `is_prod` flag was retired during promotion after the Prod backup plan rendered with a literal dev name: identity should never default, and a module that silently assumes an environment is how production resources end up wearing development names. 

7. Subnet placement is an argument, not a tag
- During Prod promotion the load balancer creation failed: two Prod public subnets were placed physically in ca-cental-1a and none in ca-central-1b, with Name tags claiming otherwise. Root cause, found by reading `modules/vpc`: the subnet resources derived count and Name tags from the availability zone list by index but never set the `availability_zone` argument, so AWS placed subnets arbitrarily at creation. Dev received distinct placement by luck; Prod did not; the defect sat undetected from Phase 2.2 because Prod had no workload and the load balancer was the first consumer that verified placement instead of trusting tags.
- Fix: `availability_zone = local.availability_zones[count.index]` on both subnet resources, so naming and placement read from one value and cannot drift. The attribute is ForceNew, so mismatched subnets replace, cascading into route table associations and NACL subnet lists; Prod was empty, making it the cheapest fix window, and the Dev plan was read to check for replacements under the standing workload.
- The general rule this earns: a tag is a claim, an argument is a fact. Any property the design depends on is set explicitly in code, never inferred from a name, a tag, or a provider default that happened to cooperate in one environment.

## Findings and accepted limitations

- **Default VPCs deleted (Finding 1 from ADR-0005, closed).** Phase 2.4 opened by deleting the default VPCs in all five accounts after verifying they were empty. VPCFlowLogsEnabled noncompliant went from five accounts to zero; Dev and Prod read COMPLIANT, and the three accounts with no VPCs read INSUFFICIENT_DATA, which is the honest verdict for a rule with nothing in scope.
- **rds.force_ssl deferred.** Application-to-database TLS is not enforced in this phase. The traffic never leaves the VPC, the security-group chain admits exactly one source, and the credential path is the phase's focus. Revisit trigger: the first workload that crosses a trust boundary inside the VPC, or any compliance requirement naming encryption in transit, whichever comes first. The parameter group change is small; the deferral is recorded so it is a decision, not an oversight.
- **Single instance, no high availability.** Once EC2 instance and a single-AZ database are a deliberate scope line for a first workload proving the platform path. The health endpoint's independence from the database is the availability lesson this phase teaches; Multi-AZ and autoscaling belong to the platform project that follows.
- **HTTP only at the load balancer.** No TLS listener, no WAF in this phase both are edge decisions for the next project, recorded here so their absence reads as scope, not incident.

## Architecture
```mermaid
    flowchart TB
        USER["Operator / browser"] --> ALB["ALB, public subnets<br />listener 80, health /health"]
        ALB --> EC2["EC2 private subnet<br/>Python service, systemd<br/>no public IP, NAT off"]
        EC2 --> RDS["RDS PostgreSQL<br/>private subnets, CMK-encrypted<br/>managed master password"]
        EC2 --> SSM["Secrets Manager<br/>interface endpoint<br/>one secret, one role"]
        EC2 --> S3["S3 gateway endpoint<br/>policy: AL2023 repo bucket only"]
        KMS["Environment CMK<br/>grants to RDS, EBS, Backup"]
        KMS -. "encrypts" .-> RDS
        BACKUP["AWS Backup<br/>vault under CMK, daily plan"]
        BACKUP --> RDS
        EICE["EC2 Instance Connect Endpoint<br/>IAM-authorized operator access"]
        EICE --> EC2
```

## Alternatives considered
| Alternative | Reason not selected |
|------------ | ------------------- |
| Password in tfvars or generated by Terraform | Puts the credential in state and in the repository's blast radius, and rotation would fight Terraform forever. RDS-managed keeps the password in one place with no drift. |
| NAT gateway for egree | Solves package installation by opening general internet egress from a private instance. The scoped gateway endpoint proves the narrower path and keeps the zero-egress posture the landing zone was designed around. |
| Bastion host for operator access | A standing, patchable, internet-adjacent instance to protect, with hand-managed keys. The Instance Connect Endpoint is IAM-authorized, ephemeral, and leaves no inbound rule. |
| AWS SDK in the service | Requires installing and trusting a dependency chain at boot with NAT off. The hand-signed request is about a page of standard-library code and makes the credential path auditable line by line. |
| RDS automated backups as the only backup system | Point-in-time recovery is valuable, but retention, vault encryption under the CMK, and restore testing are governed more explicitly through AWS Backup. The restore drill is the gate either way. |
| Containers or EKS for the first workload | The phase proves the landing zone carries a workload; orchestration is the next project's entire subject. A single instance keeps every platform decision visible. |
| Widening the instance role to read the restored secret during verification | Teaches the repository that verification justifies lossening scope. Operator credentials verify; the policy never moves. |

## Consequences
**Positive:** The landing zone now carries a real workload through the same CI path as everything else, in two environments, from one module. Data is encrypted under per-environment keys with verified cross-environment denial. The database credential exists in one place, rotates without downtime or drift, and the service heals itself through rotation. Backups are proven by restoration in both environments. Teardown and re-deployment are exercised repeatedly, not theorized.

**Trade-offs:** The interface endpoint is a standing per-AZ cost the design pays for credential access without NAT. The hand-signed SigV4 code is the operator's to maintain. Single-instance availability is a scope line, not a property to lean on. Subnet placement pinning replaces mismatched subnets wherever the old module's luck ran out, which must be planned per environment. And Prod's deletion protection makes every future teardown a deliberate two-step act, permanently, which is the point.

## Verification and review
- Service answering through the ALB in Dev and Prod, POST and GET against live database rows; stop-instance 503 and recovery captured.
- RDS and EBS encryption verified from describe output naming the environment CMK; cross-environment KMS denial captured.
- Rotation setup and password-change auto-healing built and exercised; secret-scope denial and allowance captured from the instance.
- Backup and restore completed in Dev and Prod, restored rows compared against the live service, restored instances deleted, job outputs committed.
- Conformance compliance no worse than the post-2.4.0 baseline.
- Revisit this ADR if *rds.force_ssl* is enforced, if a second instance or Multi-AZ is added, if the workload moves to containers, or if backup retention policy changes authority between AWS Backup and RDS automated backups. 

## References

- [AWS - RDS managed master user password](https://docs.aws.amazon.com/AmazonRDS/latest/UserGuide/rds-secrets-manager.html)
- [AWS - Secrets Manager rotation](https://docs.aws.amazon.com/secretsmanager/latest/userguide/rotating-secrets.html)
- [AWS - EC2 Instance Connect Endpoint](https://docs.aws.amazon.com/AWSEC2/latest/UserGuide/connect-using-eice.html)
- [AWS - KMS grants](https://docs.aws.amazon.com/kms/latest/developerguide/grants.html)
- [AWS - AWS Backup restore testing](https://docs.aws.amazon.com/aws-backup/latest/devguide/restore-testing.html)
