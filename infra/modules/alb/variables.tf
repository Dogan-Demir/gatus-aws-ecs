variable "alb_sg_id" {
  type = string

}
variable "subnets_id" {
  type = list(string)

}
variable "vpc_id" {
  type = string
}
variable "certificate_arn" {
  type = string
}