output "account_id" {
  value       = data.aws_caller_identity.current.account_id
  description = "The AWS Account ID where AWS Config was deployed"
}
output "boundary_policy" {
  value       = aws_iam_policy.boundary_policy.arn
  description = "Terraform boundary policy"
}
