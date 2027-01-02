# Phase 2.4 - First Workload, Credential Handling & Data Protection Validation

This directory contains implementation evidence for the first application workload deployed into the Secure AWS Landing Zone during phase 2.4.

The objective is to verify that the foundation established in Phases 2.0-2.3 can carry a real workload in both Dev and Prod through the existing Terraform delivery path: a public application load balancer, a private EC2 application server, and a private RDS PostgreSQL database, with environment-scoped encryption, least-privilege credential access, restricted network egress, and backups proven by restoration rather than job status alone. This phase also closes Finding 1 from ADR-0005.

## Verification Summary

| Control | Observed result |
| ------- | --------------- |
| Default VPC remediation | AWS-created default VPCs removed in ca-central-1 from all five accounts; zero noncompliant resources remain for VPCFlowLogsEnabled |
| Workload deployment | One reusable `modules/workload` instantiated in Dev and Prod; POST and GET requests through the ALB demonstrate database-backed application behavior in both environments. |
| Target health and service recovery | Prod target healthy on port 8080; stopping the Dev application instance resulted in an HTTP 503, and restarting it restored service |
| Environment-scoped KMS keys | Distinct enabled, customer-managed symmetric keys in Dev and Prod; automatic rotation enabled at a 365-day interval |
| Cross-environment isolation | A prod administrator session was denied `kms:DescribeKey` against the Dev key |
| Encryption at rest | EBS and RDS encryption evidenced with customer-managed keys; restored Dev and Prod databases use their respective environment keys |
| Database credentials | RDS-managed Secrets Manager password and rotation handling documented in ADR-0006; the application instance can retrieve its assigned database secret but is denied access to the restored database's secret |
| Private access and egress | ADR-0006 records EC2 Instance Connect Endpoint, NAT disabled, and scoped Secrets Manager and S3 endpoints; the credential endpoint's restrictive policy was exercised live |
| Dev backup and restore | On-demand RDS backup and restore completed; the restored database was available, private, CMK-encrypted, and returned the same two order records as the live application |
| Prod backup and restore | Daily plan configured with 35-day retention; on-demand RDS backp and restore completed, with the restored database private, encrypted under the Prod CMK, and its two order records matching the live application |
| Production safeguards | RDS deletion protection enabled in Prod; final snapshot retention and the two-step teardown requirement are documented in ADR-0006 |

## Evidence Index

1. Closure of Phase 2.3 Finding 1 - default VPCs

| Evidence | Verification |
| -------- | ------------ |
| [Default VPC deletion script](./delete-vpc.sh) | Shell script retained as the implementation artifact for removal of the AWS-created default VPCs |
| [Default VPC deletion verification](./default-vpc-deletion-verification.txt) | Post-deletion queries return an empty VPC list when filtered by default VPCs in all five accounts |
| [Post-cleaning aggregate compliance](./vpc-flow-logs-post-cleanup-aggregate.json) | VPCFlowLogsEnabled is COMPLIANT for the module-built VPCs in Dev and Prod |
| [Audit compliance summary](./vpc-flow-logs-audit-compliance-summary.json) | Aggregate count of two compliant resources and zero noncompliant resources |
| [Finding 1 closure note](./finding-1-closure-note.md) | The remediation sequence, disposition, and interpretation of accounts with no VPCs in scope |

**Finding 1, default VPCs - Closed:** Phase 2.3 identified one noncompliant default VPC per account. The default VPCs were removed after the emptiness checks described in the closure note. The remaining module-built VPCs in Dev and Prod are compliant; Management, Log Archive, and Audit have no VPCs in the home region and therefore no resources in scope. The post-cleanup aggregate and compliance summary establish zero noncompliant resources. The summary actually records two compliant resources, correcting zero-compliant wording in the closure note. This closes Finding 1; the member root MFA disposition in ADR-0005 is unchanged by this evidence. The deletion script is a historical artifact, not a recommended runbook: the committed ENI query passes the literal `vpc_id` rather than the selected ID, and the inventory check log counts without aborting when resources exist. Correct these checks and make the AWS profile and region explicit before reusing it.

2. Customer-managed encryption keys

| Evidence | Verification |
| -------- | ------------ |
| [Dev KMS key](./kms-dev-key.json) | Enabled, customer-managed symmetric encryption key in the Dev account |
| [Dev key policy](./kms-dev-key-policy.json) | Account delegation, Terraform deploy-role administration and key usage, with AWS-resource grants constrained by `kms:GrantIsForAWSResource` |
| [Dev key rotation](./kms-dev-rotation.json) | Automatic rotation enabled with a 365-day rotation period |
| [Prod KMS key](./kms-prod-key.json) | Separate enabled, customer-managed symmetric encryption key in the Prod account |
| [Prod key policy](./kms-prod-key-policy.json) | Equivalent policy structure, scoped to the Prod account and its deploy role |
| [Prod key rotation](./kms-prod-rotation.json) | Automatic rotation enabled with a 365-day rotation period |
| [Cross-environment KMS denial](./kms-cross-env-denial.log) | Prod SSO administrator session denied access to describe the Dev key because no resource-based policy allows it |
| [EBS encryption](./ebs-volumes-encrypted-with-cmk.png) | EC2 volume encryption status and customer-managed KMS key ID |
| [RDS encryption](./rds-encrypted-with-cmk.png) | RDS encryption configuration and customer-managed key |
| [Prod RDS encryption and deletion protection](./prod-rds-delete-protection-and-encrypted-with-cmk.png) | Production database protected against deletion and encrypted with the Prod CMK |

3. Application deployment and availability

| Evidence | Verification |
| -------- | ------------ |
| [Dev POST request through ALB](./post-product-via-alb.png) | The application accepts a new order and returns the inserted row |
| [Dev GET request through ALB](./get-products-from-alb.png) | The application reads persisted order records from PostgreSQL |
| [Prod POST request through ALB](./prod-alb-post-rest-request.png) | A write succeeds against the Prod workload |
| [Prod GET request through ALB](./prod-get-orders-rest-request-response.png) | Prod returns database-backed order records |
| [Prod ALB target health](./prod-alb-target-group-health.png) | Registered application target reports healthy on port 8080 |
| [Dev 503 with no healthy target](./503-service-temporarily-unavailable-no-healthy-target.png) | Observed user-facing failure when the single application instance is unavailable |
| [Dev service recovery](./service-restored-by-ec2-start-instances.png) | Service responds again after the application instance is restarted |

**Availability boundary:** the stop/start drill demonstrates failure detection and manual recovery, not automatic failover or high availablity. The workload deliberately has one EC2 instance and a single-AZ RDS database. Production-grade redundancy, autoscaling, and measured availability objectives are outside this phase.

**Promotion finding, subnet placement:** ADR-0006 records the Prod ALB creation failure caused by subnets whose Name tags indentified distinct availability zones but whose actual placement did not. Both subnet resources were corrected to set `availability_zone = local.availability_zones[count.index]` explicitly. This is a ForceNew change for mismatched subnets; the healthy Prod target and working application are the post-promotion evidence. The deployment failure itself is described in the ADR rather than captured as a separate artifact here.

4. Database credential handling and least privilege

| Evidence | Verification |
| -------- | ------------ |
| [Application logs from the rotation setup](./rds-rotation-setup.png) | Application pool borrow/return logs and successful GET /orders and /health responses from the rotation exercise |
| [Workload instance secret scope](./workload-instance-role-secret-scope.log) | Successful retrieval of the source database's secret; a negative control against the restored database's different secret returns AccessDeniedException because the VPC endpoint policy does not allow the request |

The application obtains credentials from IMDSv2 and signs its Secrets Manager request using SigV4. RDS owns the password through `manage_master_user_password = true`; Terraform works with the secret ARN, not the password. The workload uses a scoped instance role together with a scoped Secrets Manager interface endpoint policy. Both authorization layers must allow the request.

ADR-0006 also records the implementation and exercise of the connection-pool recovery path on PostgreSQL authentication failure (`SQLSTATE 28P01`): refresh the secret, rebuild the pool, and retry across the rotation window. The committed rotation screenshot captures application and connection-pool activity with successful requests, while the secret-scope log proves credential scoping. Neither is a standalone timing trace of the password change proving interruption-free rotation under load.

5. Dev backup and restore

| Evidence | Verification |
| -------- | ------------ |
| [Backup job completed](./prod-backup-plan.png) | AWS Backup reports COMPLETED for the Dev RDS database in `dev-backup-vault`; the recovery point ARN is retained |
| [Restore job completed](./restore-job-completed.json) | The same recovery point was restored to a new RDS instance, `restored-verify` |
| [Restored database configuration](./restored-db-instance.json) | Restored instance is available, non-public, storage-encrypted, and uses the Dev customer-managed key |
| [Restored records verification](./restored-records-verification.txt) | Two restored PostgreSQL order records match the corresponding records returned by the live ALB endpoint, including IDs, item data, prices and timestamps. |

6. Prod backup and restore

| Evidence | Verification |
| -------- | ------------ |
| [Prod backup plan](./prod-backup-plan.png) | Daily RDS backup plan targeting `prod-backup-vault`, with 35-day retention |
| [Prod backup job completed](./prod-db-backup-job-completed.json) | AWS Backup reports COMPLETED for the Prod database and records the recovery point ARN |
| [Prod restore job completed](./prod-db-backup-job-restore-status.json) | The captured Prod recovery point was restored to `workload-prod-db-restored` |
| [Prod restored database encryption](./prod-db-backup-job-restore-status.json) | The restored instance is storage-encrypted with the Prod customer-managed KMS key and is not publicly accessible |
| [Prod restored SQL and live API comparison](./prod-restored-sql-select-for-orders-and-prod-live-curl.txt) | The restored database and the live application return the same two order records |

**Restore verification:** backup job completion establishes that a recovery point exists; restore job completion establishes that AWS created a restored resource. Neither status alone proves application data is recoverable. The SQL-to-API comparisons provide the additional data-level verification. Each recorded restore job took approximately 8 minutes and 24 seconds, measured from the job's CreationDate to CompletionDate. This is observed job duration, not an end-to-end recovery time objective (RTO) or measured recovery point objective (RPO). No application cutover to the restored database was performed.

## Security Decisions

* **One workload module, explicit environment identity:** Dev and Prod use the same implementation with environment-specific variables. Prod enables deletion protection and retains a final snapshot. Disabling protection and applying that change before destroying the database is deliberate.
* **Environment-specific keys limit the blast radius:** the customer-managed keys and key policies are separate. AWS-service grants are scoped at provisioning; the workload application does not require direct KMS permissions to use its encrypted storage.
* **Database credentials never belong in infrastructure state:** RDS manages and rotates its password in Secrets Manager; Terraform passes only the secret ARN. Secret access is granted to the workload identity for its assigned database, not to every secret in the account.
* **Private does not mean unrestricted:** EC2 has no public IP, NAT rests off, and service dependencies are reached through scoped VPC paths. EC2 Instance Connect Endpoint is the operator access pattern, rather than a publicly accessible SSH endpoint or standing bastion.
* **Restoration does not justify privilege expansion:** a restored RDS instance has its own managed secret. The workload's existing authorization remains scoped to the live database; operators verify the restored resource separately. A real cutover would require an explicit update to the secret ARN through Terraform.
* **A backup is a hypothesis until restored:** the Dev and Prod restore drills compare actual persisted records against the application, not merely AWS service status.
* **Placement is an argument, not a tag:** resources whose architecture depends on availability-zone placement must set that placement explicitly. A Name tag is not evidence of physical placement.

**Accepted limitations:** HTTP only at the ALB, no WAF, database TLS not enforced by `rds.force_ssl`, and no high-availability compute or database topology. These remain documented scope decisions rather than controls claimed as implemented. Cross-region disaster recovery and production RTO/RPO validation were not demonstrated.

The rationale for these decisions, environment deltas, and the promotion finding is documented in [ADR-0006 - First Workload, Credential Handling, and Data Protection](../../adr/0006-first-workload-and-data-protection.md). The previous finding disposition is recorded in [ADR-0005](../../adr/0005-guardrails-and-detective-controls.md)

**Result:** Phase 2.4 evidence demonstrates a working database-backed workload in Dev and Prod on the landing-zone foundation; environment-specific customer-managed encryption keys with a live cross-environment denial; scoped database credential access with a negative test; observed application failure and recovery; successful backup and restore drills with data-level verification in both environments; and closure of the default-VPC compliance finding. The workload is the first proof that the landing zone can host an application, not a claim of production-grade high availability or disaster recovery.
