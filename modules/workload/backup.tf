resource "aws_backup_vault" {
  name        = "${var.is_prod ? "prod" : "dev"}-backup-vault"
  kms_key_arn = var.kms_key_arn
}
