resource "aws_ecr_repository" "gatus_ecr" {
  name = var.repo_name
  image_scanning_configuration {
    scan_on_push = true
  }
}