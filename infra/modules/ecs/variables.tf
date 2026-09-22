variable "subnet_a" {
  type = string
}
variable "subnet_b" {
  type = string
}
variable "ecs_sg" {
  type = string
}
variable "ecr_repo" {
  type = string
}
variable "image_tag" {
  type = string
}
variable "cluster_name" {
  type = string
}
variable "service_name" {
  type = string
}
variable "cpu_amount" {
  type = number
}
variable "memory_amount" {
  type = number
}
variable "container_port" {
  type = number
}
variable "desired_task_count" {
  type = number
}
variable "target_group_arn" {
  type = string
}