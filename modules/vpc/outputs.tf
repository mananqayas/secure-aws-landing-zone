output "vpc_id" {
  value       = aws_vpc.main.id
  description = "VPC Id"
}

output "public_subnet_ids" {
  value       = aws_subnets.public_subnets[*].id
  description = "VPC's public subnet ids list"

}

output "private_subnet_ids" {
  value       = aws_subnets.private_subnets[*].id
  description = "VPC's private subnet ids list"
}
