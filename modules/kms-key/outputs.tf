output "key_arn" {
  value       = aws_kms_key.kms_key.arn
  description = "Key arn"
}

output "key_id" {
  value       = aws_kms_key.kms_key.key_id
  description = "Key arn"
}
