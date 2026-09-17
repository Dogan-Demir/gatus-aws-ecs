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

variable "repo_name" {
  type    = string
  default = "gatus"
}


