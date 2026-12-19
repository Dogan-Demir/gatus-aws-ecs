output "vpc_id" {
  description = "ID of the VPC"
  value       = aws_vpc.gatus_vpc.id
}

output "public_subnet_ids" {
  description = "Ids of the public subnets "
  value       = values(aws_subnet.public_subnet)[*].id
}

output "private_subnet_ids" {
  description = "Ids of the private subnets "
  value       = values(aws_subnet.private_subnet)[*].id
}