output "vpc_id" {
  description = "ID of the VPC"
  value       = aws_vpc.gatus_vpc.id
}
output "subnet_a_id" {
  description = "ID of subnet A"
  value       = aws_subnet.subnetA.id
}
output "subnet_b_id" {
  description = "ID of subnet b"
  value       = aws_subnet.subnetB.id
}