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
