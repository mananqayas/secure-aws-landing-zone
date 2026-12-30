resource "aws_backup_vault" "backup_vault" {
  name        = "${var.is_prod ? "prod" : "dev"}-backup-vault"
  kms_key_arn = var.kms_key_arn
}

data "aws_iam_policy_document" "backup_role_assume_policy" {
  statement {
    sid     = "RoleAssumePolicy"
    actions = ["sts:AssumeRole"]
    principals {
      type        = "Service"
      identifiers = ["backup.amazonaws.com"]
    }
  }
}

resource "aws_iam_role" "backup_role" {

  name                 = "terraform-backup"
  assume_role_policy   = data.aws_iam_policy_document.backup_role_assume_policy.json
  permissions_boundary = "arn:aws:iam::${data.aws_caller_identity.current.account_id}:policy/terraform-boundary"

}

resource "aws_iam_role_policy_attachment" "backup_role_policy_attachment" {
  role       = aws_iam_role.backup_role.name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AWSBackupServiceRolePolicyForBackup"

}

resource "aws_iam_role_policy_attachment" "backup_role_restore_policy" {
  role       = aws_iam_role.backup_role.name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AWSBackupServiceRolePolicyForRestores"
}


resource "aws_backup_plan" "rds_plan" {
  name = "${var.is_prod ? "prod" : "dev"}-rds-daily-plan"

  rule {
    rule_name         = "daily-backup-rule"
    target_vault_name = aws_backup_vault.backup_vault.name
    schedule          = "cron(0 5 * * ? *)" # Runs daily at 05:00 UTC

    lifecycle {
      delete_after = var.aws_backup_plan_lifecycle_period # Retain dev backups for 7 days
    }
  }
}

resource "aws_backup_selection" "rds_selection" {
  name         = "${var.is_prod ? "prod" : "dev"}-rds-selection"
  iam_role_arn = aws_iam_role.backup_role.arn
  plan_id      = aws_backup_plan.rds_plan.id

  resources = [aws_db_instance.db.arn]
}

