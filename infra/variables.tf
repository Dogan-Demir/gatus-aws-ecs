variable "vpc_cidr" {
  type    = string
  default = "10.0.0.0/16"
}
variable "subnet_a_cidr" {
  type    = string
  default = "10.0.0.0/24"
}
variable "subnet_b_cidr" {
  type    = string
  default = "10.0.1.0/24"
}
variable "subnet_a_availability_zone" {
  type    = string
  default = "eu-west-2a"
}
variable "subnet_b_availability_zone" {
  type    = string
  default = "eu-west-2b"
}

variable "azs" {
  type    = list(string)
  default = ["eu-west-2a", "eu-west-2b"]
}
variable "repo_name" {
  type    = string
  default = "gatus"
}

variable "memory_amount" {
  type    = number
  default = 512
}
variable "cpu_amount" {
  type    = number
  default = 256
}

variable "service_name" {
  type    = string
  default = "gatus-service"
}
variable "image_tag" {
  type    = string
  default = "gatus-v2"
}
variable "container_port" {
  type    = number
  default = 8080
}

variable "desired_task_count" {
  type    = number
  default = 1
}

variable "cluster_name" {
  type    = string
  default = "gatus-cluster"
}

variable "domain_name" {
  type    = string
  default = "gatus.dogandevops.uk"
}

