data "aws_caller_identity" "current" {}

#Create terraform boundary policy


#1. Data source for policy json
#2. Create AWS IAM Policy

data "aws_iam_policy_document" "boundary_policy_document" {

  statement {
    sid         = "AllowAllButIAM"
    resources   = ["*"]
    not_actions = ["iam:*"]
  }
  dynamic "statement" {
    for_each = var.enable_workload_instance_profile_role ? [1] : []
    content {
      sid    = "WorkloadInstanceProfileManage"
      effect = "Allow"
      actions = [
        "iam:CreateInstanceProfile",
        "iam:AddRoleToInstanceProfile",
        "iam:RemoveRoleFromInstanceProfile",
        "iam:GetInstanceProfile",
        "iam:DeleteInstanceProfile",
        "iam:TagInstanceProfile",
        "iam:UntagInstanceProfile"
      ]

      resources = ["arn:aws:iam::${data.aws_caller_identity.current.account_id}:instance-profile/terraform-*"]
    }
  }
  # Terraform backup IAM Pass Role for aws_backup_selection
  dynamic "statement" {
    for_each = var.enable_backup_iam_pass_role ? [1] : []
    content {
      sid       = "WorkloadPassRoleToBackup"
      effect    = "Allow"
      actions   = ["iam:PassRole"]
      resources = ["arn:aws:iam::${data.aws_caller_identity.current.account_id}:role/terraform-backup"]
      condition {
        test     = "StringEquals"
        variable = "iam:PassedToService"
        values   = ["backup.amazonaws.com"]
      }
    }
  }
  dynamic "statement" {
    for_each = var.enable_ec2_iam_pass_role ? [1] : []
    content {
      sid       = "WorkloadPassRoleToEC2"
      effect    = "Allow"
      actions   = ["iam:PassRole"]
      resources = ["arn:aws:iam::${data.aws_caller_identity.current.account_id}:role/terraform-workload"]
      condition {
        test     = "StringEquals"
        variable = "iam:PassedToService"
        values   = ["ec2.amazonaws.com"]
      }
    }
  }

  # AWSServiceRoleForBackup Statement 1
  dynamic "statement" {
    for_each = var.enable_backup_slr ? [1] : []
    content {
      sid       = "BackupSLRCreate"
      effect    = "Allow"
      actions   = ["iam:CreateServiceLinkedRole"]
      resources = ["arn:aws:iam::${data.aws_caller_identity.current.account_id}:role/aws-service-role/backup.amazonaws.com/AWSServiceRoleForBackup"]
      condition {
        test     = "StringEquals"
        variable = "iam:AWSServiceName"
        values   = ["backup.amazonaws.com"]
      }
    }
  }
  # AWSServiceRoleForBackup Statement 2
  dynamic "statement" {
    for_each = var.enable_backup_slr ? [1] : []
    content {
      sid       = "BackupSLRRead"
      effect    = "Allow"
      actions   = ["iam:GetRole", "iam:ListRolePolicies", "iam:GetRolePolicy", "iam:ListAttachedRolePolicies"]
      resources = ["arn:aws:iam::${data.aws_caller_identity.current.account_id}:role/aws-service-role/backup.amazonaws.com/AWSServiceRoleForBackup"]
    }
  }
  # AWSServiceRoleForBackupRestoreTesting Statement 1
  dynamic "statement" {
    for_each = var.enable_backup_restore_slr ? [1] : []
    content {
      sid       = "BackupRestoreSLRCreate"
      effect    = "Allow"
      actions   = ["iam:CreateServiceLinkedRole"]
      resources = ["arn:aws:iam::${data.aws_caller_identity.current.account_id}:role/aws-service-role/restore-testing.backup.amazonaws.com/AWSServiceRoleForBackupRestoreTesting"]
      condition {
        test     = "StringEquals"
        variable = "iam:AWSServiceName"
        values   = ["restore-testing.backup.amazonaws.com"]
      }
    }
  }
  # AWSServiceRoleForBackupRestoreTesting Statement 2
  dynamic "statement" {
    for_each = var.enable_backup_restore_slr ? [1] : []
    content {
      sid       = "BackupRestoreSLRRead"
      effect    = "Allow"
      actions   = ["iam:GetRole", "iam:ListRolePolicies", "iam:GetRolePolicy", "iam:ListAttachedRolePolicies"]
      resources = ["arn:aws:iam::${data.aws_caller_identity.current.account_id}:role/aws-service-role/restore-testing.backup.amazonaws.com/AWSServiceRoleForBackupRestoreTesting"]
    }
  }
  dynamic "statement" {
    for_each = var.enable_rds_slr ? [1] : []
    content {
      sid       = "RDSSLRCreate"
      effect    = "Allow"
      actions   = ["iam:CreateServiceLinkedRole"]
      resources = ["arn:aws:iam::${data.aws_caller_identity.current.account_id}:role/aws-service-role/rds.amazonaws.com/AWSServiceRoleForRDS"]
      condition {
        test     = "StringEquals"
        variable = "iam:AWSServiceName"
        values   = ["rds.amazonaws.com"]
      }
    }
  }
  dynamic "statement" {
    for_each = var.enable_rds_slr ? [1] : []
    content {
      sid       = "RDSSLRRead"
      effect    = "Allow"
      actions   = ["iam:GetRole", "iam:ListRolePolicies", "iam:GetRolePolicy", "iam:ListAttachedRolePolicies"]
      resources = ["arn:aws:iam::${data.aws_caller_identity.current.account_id}:role/aws-service-role/rds.amazonaws.com/AWSServiceRoleForRDS"]
    }
  }
  dynamic "statement" {
    for_each = var.enable_eice_slr ? [1] : []
    content {
      sid       = "EICESLRCreate"
      actions   = ["iam:CreateServiceLinkedRole"]
      effect    = "Allow"
      resources = ["arn:aws:iam::${data.aws_caller_identity.current.account_id}:role/aws-service-role/ec2-instance-connect.amazonaws.com/AWSServiceRoleForEc2InstanceConnect"]
      condition {
        test     = "StringEquals"
        variable = "iam:AWSServiceName"
        values   = ["ec2-instance-connect.amazonaws.com"]
      }
    }
  }
  dynamic "statement" {
    for_each = var.enable_eice_slr ? [1] : []
    content {
      sid       = "EICESLRRead"
      actions   = ["iam:GetRole", "iam:GetRolePolicy", "iam:ListAttachedRolePolicies", "iam:ListRolePolicies"]
      effect    = "Allow"
      resources = ["arn:aws:iam::${data.aws_caller_identity.current.account_id}:role/aws-service-role/ec2-instance-connect.amazonaws.com/AWSServiceRoleForEc2InstanceConnect"]
    }
  }
  dynamic "statement" {
    for_each = var.enable_elb_slr ? [1] : []
    content {
      sid       = "ELBSLRCreate"
      actions   = ["iam:CreateServiceLinkedRole"]
      resources = ["arn:aws:iam::${data.aws_caller_identity.current.account_id}:role/aws-service-role/elasticloadbalancing.amazonaws.com/AWSServiceRoleForElasticLoadBalancing"]
      effect    = "Allow"
      condition {
        test     = "StringEquals"
        variable = "iam:AWSServiceName"
        values   = ["elasticloadbalancing.amazonaws.com"]
      }
    }
  }
  dynamic "statement" {
    for_each = var.enable_elb_slr ? [1] : []
    content {
      sid       = "ELBSLRRead"
      actions   = ["iam:GetRole", "iam:ListRolePolicies", "iam:GetRolePolicy", "iam:ListAttachedRolePolicies"]
      resources = ["arn:aws:iam::${data.aws_caller_identity.current.account_id}:role/aws-service-role/elasticloadbalancing.amazonaws.com/AWSServiceRoleForElasticLoadBalancing"]
      effect    = "Allow"
    }
  }
  statement {
    sid       = "ConfigSLRCreate"
    actions   = ["iam:CreateServiceLinkedRole"]
    resources = ["arn:aws:iam::${data.aws_caller_identity.current.account_id}:role/aws-service-role/config.amazonaws.com/AWSServiceRoleForConfig"]
    condition {
      test     = "StringEquals"
      variable = "iam:AWSServiceName"
      values   = ["config.amazonaws.com"]
    }
  }
  dynamic "statement" {
    for_each = var.enable_config_aggregator ? [1] : []
    content {
      sid       = "AllowIAMPassRole"
      actions   = ["iam:PassRole"]
      resources = ["arn:aws:iam::${data.aws_caller_identity.current.account_id}:role/terraform-config-aggregator"]
      effect    = "Allow"
      condition {
        test     = "StringEquals"
        variable = "iam:PassedToService"
        values   = ["config.amazonaws.com"]
      }
    }
  }

  dynamic "statement" {
    for_each = var.is_audit_account ? [1] : []
    content {
      sid       = "ConfigConformsSLRCreate"
      actions   = ["iam:CreateServiceLinkedRole"]
      effect    = "Allow"
      resources = ["arn:aws:iam::${data.aws_caller_identity.current.account_id}:role/aws-service-role/config-conforms.amazonaws.com/AWSServiceRoleForConfigConforms"]
      condition {
        test     = "StringEquals"
        variable = "iam:AWSServiceName"
        values   = ["config-conforms.amazonaws.com"]
      }
    }
  }
  dynamic "statement" {
    for_each = var.is_audit_account ? [1] : []
    content {
      sid       = "ConfigMultiAccountSetupSLRCreate"
      actions   = ["iam:CreateServiceLinkedRole"]
      effect    = "Allow"
      resources = ["arn:aws:iam::${data.aws_caller_identity.current.account_id}:role/aws-service-role/config-multiaccountsetup.amazonaws.com/AWSServiceRoleForConfigMultiAccountSetup"]
      condition {
        test     = "StringEquals"
        variable = "iam:AWSServiceName"
        values   = ["config-multiaccountsetup.amazonaws.com"]
      }
    }
  }

  dynamic "statement" {
    for_each = var.is_audit_account ? [1] : []
    content {
      sid = "ReadConfigConformsAndMultiAccountSetupSLR"
      actions = [
        "iam:GetRole",
        "iam:GetRolePolicy",
        "iam:ListRolePolicies",
        "iam:ListAttachedRolePolicies"
      ]

      effect    = "Allow"
      resources = ["arn:aws:iam::${data.aws_caller_identity.current.account_id}:role/aws-service-role/config-conforms.amazonaws.com/AWSServiceRoleForConfigConforms", "arn:aws:iam::${data.aws_caller_identity.current.account_id}:role/aws-service-role/config-multiaccountsetup.amazonaws.com/AWSServiceRoleForConfigMultiAccountSetup"]
    }
  }
  statement {
    sid = "MemberIAMManage"
    actions = [
      "iam:AttachRolePolicy",
      "iam:DetachRolePolicy",
      "iam:CreatePolicy",
      "iam:CreatePolicyVersion",
      "iam:DeletePolicy",
      "iam:DeletePolicyVersion",
      "iam:ListInstanceProfilesForRole",
      "iam:SetDefaultPolicyVersion",
      "iam:DeleteRole",
      "iam:GetRole",
      "iam:GetPolicy",
      "iam:GetPolicyVersion",
      "iam:ListAttachedRolePolicies",
      "iam:ListRolePolicies",
      "iam:ListPolicyVersions",
      "iam:UpdateRole",
      "iam:UpdateAssumeRolePolicy",
      "iam:TagRole",
      "iam:UntagRole"
    ]
    resources = [
      "arn:aws:iam::${data.aws_caller_identity.current.account_id}:role/terraform-*",
      "arn:aws:iam::${data.aws_caller_identity.current.account_id}:policy/terraform-*"
    ]
  }
  statement {
    sid = "GetConfigServiceRole"
    actions = [
      "iam:GetRole",
      "iam:ListRolePolicies",
      "iam:GetRolePolicy",
      "iam:ListAttachedRolePolicies"
    ]
    effect    = "Allow"
    resources = ["arn:aws:iam::${data.aws_caller_identity.current.account_id}:role/aws-service-role/config.amazonaws.com/AWSServiceRoleForConfig"]
  }
  statement {
    sid       = "ConfigSLRPassRole"
    actions   = ["iam:PassRole"]
    resources = ["arn:aws:iam::${data.aws_caller_identity.current.account_id}:role/aws-service-role/config.amazonaws.com/AWSServiceRoleForConfig"]
    effect    = "Allow"
    condition {
      test     = "StringEquals"
      variable = "iam:PassedToService"
      values   = ["config.amazonaws.com"]
    }
  }
  statement {
    sid       = "MemberCreateRole"
    actions   = ["iam:CreateRole"]
    resources = ["arn:aws:iam::${data.aws_caller_identity.current.account_id}:role/terraform-*"]
    condition {
      test     = "StringEquals"
      variable = "iam:PermissionsBoundary"
      values   = ["arn:aws:iam::${data.aws_caller_identity.current.account_id}:policy/terraform-boundary"]
    }
  }
  statement {
    sid = "AllowGetRoleOnOAA"
    actions = [
      "iam:GetRole",
      "iam:ListRolePolicies",
      "iam:GetRolePolicy",
      "iam:ListAttachedRolePolicies"
    ]
    resources = ["arn:aws:iam::${data.aws_caller_identity.current.account_id}:role/OrganizationAccountAccessRole"]
  }
}

data "aws_iam_policy_document" "plan_trust" {
  statement {
    actions = ["sts:AssumeRole"]
    principals {
      type        = "AWS"
      identifiers = ["arn:aws:iam::${var.management_account_id}:role/plan-role"]
    }
  }
}

resource "aws_iam_policy" "boundary_policy" {
  name   = "terraform-boundary"
  policy = data.aws_iam_policy_document.boundary_policy_document.json
}

resource "aws_iam_role" "terraform_plan" {
  name                 = "terraform-plan"
  assume_role_policy   = data.aws_iam_policy_document.plan_trust.json
  permissions_boundary = aws_iam_policy.boundary_policy.arn
}

resource "aws_iam_role_policy_attachment" "plan_readonly" {
  role       = aws_iam_role.terraform_plan.name
  policy_arn = "arn:aws:iam::aws:policy/ReadOnlyAccess"
}

# 2 policy for terraform-deploy role
data "aws_iam_policy_document" "deploy_identity_policy_doc" {
  statement {
    sid         = "AllowAllButIAM"
    resources   = ["*"]
    not_actions = ["iam:*"]
  }
  # AWSServiceRoleForBackup Statement 1
  dynamic "statement" {
    for_each = var.enable_backup_slr ? [1] : []
    content {
      sid       = "BackupSLRCreate"
      effect    = "Allow"
      actions   = ["iam:CreateServiceLinkedRole"]
      resources = ["arn:aws:iam::${data.aws_caller_identity.current.account_id}:role/aws-service-role/backup.amazonaws.com/AWSServiceRoleForBackup"]
      condition {
        test     = "StringEquals"
        variable = "iam:AWSServiceName"
        values   = ["backup.amazonaws.com"]
      }
    }
  }
  # Terraform backup IAM Pass Role for aws_backup_selection
  dynamic "statement" {
    for_each = var.enable_backup_iam_pass_role ? [1] : []
    content {
      sid       = "WorkloadPassRoleToBackup"
      effect    = "Allow"
      actions   = ["iam:PassRole"]
      resources = ["arn:aws:iam::${data.aws_caller_identity.current.account_id}:role/terraform-backup"]
      condition {
        test     = "StringEquals"
        variable = "iam:PassedToService"
        values   = ["backup.amazonaws.com"]
      }
    }
  }
  # AWSServiceRoleForBackup Statement 2
  dynamic "statement" {
    for_each = var.enable_backup_slr ? [1] : []
    content {
      sid       = "BackupSLRRead"
      effect    = "Allow"
      actions   = ["iam:GetRole", "iam:ListRolePolicies", "iam:GetRolePolicy", "iam:ListAttachedRolePolicies"]
      resources = ["arn:aws:iam::${data.aws_caller_identity.current.account_id}:role/aws-service-role/backup.amazonaws.com/AWSServiceRoleForBackup"]
    }
  }
  # AWSServiceRoleForBackupRestoreTesting Statement 1
  dynamic "statement" {
    for_each = var.enable_backup_restore_slr ? [1] : []
    content {
      sid       = "BackupRestoreSLRCreate"
      effect    = "Allow"
      actions   = ["iam:CreateServiceLinkedRole"]
      resources = ["arn:aws:iam::${data.aws_caller_identity.current.account_id}:role/aws-service-role/restore-testing.backup.amazonaws.com/AWSServiceRoleForBackupRestoreTesting"]
      condition {
        test     = "StringEquals"
        variable = "iam:AWSServiceName"
        values   = ["restore-testing.backup.amazonaws.com"]
      }
    }
  }
  # AWSServiceRoleForBackupRestoreTesting Statement 2
  dynamic "statement" {
    for_each = var.enable_backup_restore_slr ? [1] : []
    content {
      sid       = "BackupRestoreSLRRead"
      effect    = "Allow"
      actions   = ["iam:GetRole", "iam:ListRolePolicies", "iam:GetRolePolicy", "iam:ListAttachedRolePolicies"]
      resources = ["arn:aws:iam::${data.aws_caller_identity.current.account_id}:role/aws-service-role/restore-testing.backup.amazonaws.com/AWSServiceRoleForBackupRestoreTesting"]
    }
  }
  dynamic "statement" {
    for_each = var.enable_workload_instance_profile_role ? [1] : []
    content {
      sid    = "WorkloadInstanceProfileManage"
      effect = "Allow"
      actions = [
        "iam:CreateInstanceProfile",
        "iam:AddRoleToInstanceProfile",
        "iam:RemoveRoleFromInstanceProfile",
        "iam:GetInstanceProfile",
        "iam:DeleteInstanceProfile",
        "iam:TagInstanceProfile",
        "iam:UntagInstanceProfile"
      ]

      resources = ["arn:aws:iam::${data.aws_caller_identity.current.account_id}:instance-profile/terraform-*"]
    }
  }

  dynamic "statement" {
    for_each = var.enable_ec2_iam_pass_role ? [1] : []
    content {
      sid       = "WorkloadPassRoleToEC2"
      effect    = "Allow"
      actions   = ["iam:PassRole"]
      resources = ["arn:aws:iam::${data.aws_caller_identity.current.account_id}:role/terraform-workload"]
      condition {
        test     = "StringEquals"
        variable = "iam:PassedToService"
        values   = ["ec2.amazonaws.com"]
      }
    }
  }
  dynamic "statement" {
    for_each = var.enable_rds_slr ? [1] : []
    content {
      sid       = "RDSSLRCreate"
      effect    = "Allow"
      actions   = ["iam:CreateServiceLinkedRole"]
      resources = ["arn:aws:iam::${data.aws_caller_identity.current.account_id}:role/aws-service-role/rds.amazonaws.com/AWSServiceRoleForRDS"]
      condition {
        test     = "StringEquals"
        variable = "iam:AWSServiceName"
        values   = ["rds.amazonaws.com"]
      }
    }
  }
  dynamic "statement" {
    for_each = var.enable_rds_slr ? [1] : []
    content {
      sid       = "RDSSLRRead"
      effect    = "Allow"
      actions   = ["iam:GetRole", "iam:ListRolePolicies", "iam:GetRolePolicy", "iam:ListAttachedRolePolicies"]
      resources = ["arn:aws:iam::${data.aws_caller_identity.current.account_id}:role/aws-service-role/rds.amazonaws.com/AWSServiceRoleForRDS"]
    }
  }
  dynamic "statement" {
    for_each = var.enable_eice_slr ? [1] : []
    content {
      sid       = "EICESLRCreate"
      actions   = ["iam:CreateServiceLinkedRole"]
      effect    = "Allow"
      resources = ["arn:aws:iam::${data.aws_caller_identity.current.account_id}:role/aws-service-role/ec2-instance-connect.amazonaws.com/AWSServiceRoleForEc2InstanceConnect"]
      condition {
        test     = "StringEquals"
        variable = "iam:AWSServiceName"
        values   = ["ec2-instance-connect.amazonaws.com"]
      }
    }
  }
  dynamic "statement" {
    for_each = var.enable_eice_slr ? [1] : []
    content {
      sid       = "EICESLRRead"
      actions   = ["iam:GetRole", "iam:GetRolePolicy", "iam:ListAttachedRolePolicies", "iam:ListRolePolicies"]
      effect    = "Allow"
      resources = ["arn:aws:iam::${data.aws_caller_identity.current.account_id}:role/aws-service-role/ec2-instance-connect.amazonaws.com/AWSServiceRoleForEc2InstanceConnect"]
    }
  }
  dynamic "statement" {
    for_each = var.enable_elb_slr ? [1] : []
    content {
      sid       = "ELBSLRCreate"
      actions   = ["iam:CreateServiceLinkedRole"]
      resources = ["arn:aws:iam::${data.aws_caller_identity.current.account_id}:role/aws-service-role/elasticloadbalancing.amazonaws.com/AWSServiceRoleForElasticLoadBalancing"]
      effect    = "Allow"
      condition {
        test     = "StringEquals"
        variable = "iam:AWSServiceName"
        values   = ["elasticloadbalancing.amazonaws.com"]
      }
    }
  }
  dynamic "statement" {
    for_each = var.enable_elb_slr ? [1] : []
    content {
      sid       = "ELBSLRRead"
      actions   = ["iam:GetRole", "iam:ListRolePolicies", "iam:GetRolePolicy", "iam:ListAttachedRolePolicies"]
      resources = ["arn:aws:iam::${data.aws_caller_identity.current.account_id}:role/aws-service-role/elasticloadbalancing.amazonaws.com/AWSServiceRoleForElasticLoadBalancing"]
      effect    = "Allow"
    }
  }
  dynamic "statement" {
    for_each = var.enable_config_aggregator ? [1] : []
    content {
      sid       = "AllowIAMPassRole"
      actions   = ["iam:PassRole"]
      resources = ["arn:aws:iam::${data.aws_caller_identity.current.account_id}:role/terraform-config-aggregator"]
      effect    = "Allow"
      condition {
        test     = "StringEquals"
        variable = "iam:PassedToService"
        values   = ["config.amazonaws.com"]
      }
    }
  }
  statement {
    sid       = "ConfigSLRCreate"
    actions   = ["iam:CreateServiceLinkedRole"]
    resources = ["arn:aws:iam::${data.aws_caller_identity.current.account_id}:role/aws-service-role/config.amazonaws.com/AWSServiceRoleForConfig"]
    condition {
      test     = "StringEquals"
      variable = "iam:AWSServiceName"
      values   = ["config.amazonaws.com"]
    }
  }
  dynamic "statement" {
    for_each = var.is_audit_account ? [1] : []
    content {
      sid       = "ConfigConformsSLRCreate"
      actions   = ["iam:CreateServiceLinkedRole"]
      effect    = "Allow"
      resources = ["arn:aws:iam::${data.aws_caller_identity.current.account_id}:role/aws-service-role/config-conforms.amazonaws.com/AWSServiceRoleForConfigConforms"]
      condition {
        test     = "StringEquals"
        variable = "iam:AWSServiceName"
        values   = ["config-conforms.amazonaws.com"]
      }
    }
  }
  dynamic "statement" {
    for_each = var.is_audit_account ? [1] : []
    content {
      sid       = "ConfigMultiAccountSetupSLRCreate"
      actions   = ["iam:CreateServiceLinkedRole"]
      effect    = "Allow"
      resources = ["arn:aws:iam::${data.aws_caller_identity.current.account_id}:role/aws-service-role/config-multiaccountsetup.amazonaws.com/AWSServiceRoleForConfigMultiAccountSetup"]
      condition {
        test     = "StringEquals"
        variable = "iam:AWSServiceName"
        values   = ["config-multiaccountsetup.amazonaws.com"]
      }
    }
  }

  dynamic "statement" {
    for_each = var.is_audit_account ? [1] : []
    content {
      sid = "ReadConfigConformsAndMultiAccountSetupSLR"
      actions = [
        "iam:GetRole",
        "iam:GetRolePolicy",
        "iam:ListRolePolicies",
        "iam:ListAttachedRolePolicies"
      ]

      effect    = "Allow"
      resources = ["arn:aws:iam::${data.aws_caller_identity.current.account_id}:role/aws-service-role/config-conforms.amazonaws.com/AWSServiceRoleForConfigConforms", "arn:aws:iam::${data.aws_caller_identity.current.account_id}:role/aws-service-role/config-multiaccountsetup.amazonaws.com/AWSServiceRoleForConfigMultiAccountSetup"]
    }
  }
  statement {
    sid    = "MemberIAMManage"
    effect = "Allow"
    actions = [
      "iam:AttachRolePolicy",
      "iam:DetachRolePolicy",
      "iam:CreatePolicy",
      "iam:CreatePolicyVersion",
      "iam:DeletePolicy",
      "iam:ListInstanceProfilesForRole",
      "iam:DeletePolicyVersion",
      "iam:SetDefaultPolicyVersion",
      "iam:DeleteRole",
      "iam:GetRole",
      "iam:GetPolicy",
      "iam:GetPolicyVersion",
      "iam:ListAttachedRolePolicies",
      "iam:ListRolePolicies",
      "iam:ListPolicyVersions",
      "iam:UpdateRole",
      "iam:UpdateAssumeRolePolicy",
      "iam:TagRole",
      "iam:UntagRole"
    ]
    resources = [
      "arn:aws:iam::${data.aws_caller_identity.current.account_id}:role/terraform-*", "arn:aws:iam::${data.aws_caller_identity.current.account_id}:policy/terraform-*"
    ]
  }
  statement {
    sid       = "MemberCreateRole"
    actions   = ["iam:CreateRole"]
    resources = ["arn:aws:iam::${data.aws_caller_identity.current.account_id}:role/terraform-*"]
    condition {
      test     = "StringEquals"
      variable = "iam:PermissionsBoundary"
      values   = ["arn:aws:iam::${data.aws_caller_identity.current.account_id}:policy/terraform-boundary"]
    }

  }

  statement {
    sid    = "MemberProtect"
    effect = "Deny"
    not_actions = [
      "iam:GetRole",
      "iam:GetPolicy",
      "iam:GetPolicyVersion",
      "iam:ListAttachedRolePolicies",
      "iam:ListRolePolicies",
      "iam:ListPolicyVersions"
    ]
    resources = [
      aws_iam_policy.boundary_policy.arn,
      aws_iam_role.terraform_plan.arn,
      aws_iam_role.terraform_deploy_role.arn,
      "arn:aws:iam::${data.aws_caller_identity.current.account_id}:role/OrganizationAccountAccessRole"
    ]
  }

  statement {
    sid = "GetConfigServiceRole"
    actions = [
      "iam:GetRole",
      "iam:ListRolePolicies",
      "iam:GetRolePolicy",
      "iam:ListAttachedRolePolicies"
    ]
    effect    = "Allow"
    resources = ["arn:aws:iam::${data.aws_caller_identity.current.account_id}:role/aws-service-role/config.amazonaws.com/AWSServiceRoleForConfig"]
  }
  statement {
    sid       = "ConfigSLRPassRole"
    actions   = ["iam:PassRole"]
    resources = ["arn:aws:iam::${data.aws_caller_identity.current.account_id}:role/aws-service-role/config.amazonaws.com/AWSServiceRoleForConfig"]
    effect    = "Allow"
    condition {
      test     = "StringEquals"
      variable = "iam:PassedToService"
      values   = ["config.amazonaws.com"]
    }
  }

  statement {
    sid = "AllowGetRoleOnOAA"
    actions = [
      "iam:GetRole",
      "iam:ListRolePolicies",
      "iam:GetRolePolicy",
      "iam:ListAttachedRolePolicies"
    ]
    resources = ["arn:aws:iam::${data.aws_caller_identity.current.account_id}:role/OrganizationAccountAccessRole"]
  }
}

resource "aws_iam_policy" "deploy_role_policy" {
  name   = "terraform-deploy-role-policy"
  policy = data.aws_iam_policy_document.deploy_identity_policy_doc.json
}

data "aws_iam_policy_document" "deploy_role_assume_policy_doc" {
  statement {
    effect = "Allow"
    principals {
      type        = "AWS"
      identifiers = ["arn:aws:iam::${var.management_account_id}:role/apply-role"]
    }
    actions = ["sts:AssumeRole"]
  }
}

resource "aws_iam_role" "terraform_deploy_role" {
  name                 = "terraform-deploy"
  assume_role_policy   = data.aws_iam_policy_document.deploy_role_assume_policy_doc.json
  permissions_boundary = aws_iam_policy.boundary_policy.arn
}

resource "aws_iam_role_policy_attachment" "attach_deploy_role_policy" {
  role       = aws_iam_role.terraform_deploy_role.name
  policy_arn = aws_iam_policy.deploy_role_policy.arn
}

data "aws_iam_policy_document" "oaa_trust" {

  statement {
    actions = ["sts:AssumeRole"]
    principals {
      type        = "AWS"
      identifiers = ["arn:aws:iam::${var.management_account_id}:root"]
    }

  }

}
resource "aws_iam_role" "oaa" {
  name                 = "OrganizationAccountAccessRole"
  assume_role_policy   = data.aws_iam_policy_document.oaa_trust.json
  permissions_boundary = aws_iam_policy.boundary_policy.arn

  lifecycle {
    ignore_changes = [
      assume_role_policy, description, max_session_duration, tags
    ]
  }

}

import {
  to = aws_iam_role.oaa
  id = "OrganizationAccountAccessRole"
}

resource "aws_s3_account_public_access_block" "this" {

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_ebs_encryption_by_default" "this" {
  enabled = true
}
