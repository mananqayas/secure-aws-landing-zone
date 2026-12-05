output "vpc_id" {
  value       = aws_vpc.main.id
  description = "VPC Id"
}

output "public_subnet_ids" {
  value       = aws_subnet.public_subnets[*].id
  description = "VPC's public subnet ids list"

}

output "private_subnet_ids" {
  value       = aws_subnet.private_subnets[*].id
  description = "VPC's private subnet ids list"
}

output "s3_prefix_list" {
  description = "s3_prefix_list export"
  value       = aws_vpc_endpoint.s3.prefix_list_id
}
