terraform {
  backend "s3" {
    bucket       = "dogan-gatus-terraform-state"
    key          = "bootstrap/terraform.tfstate"
    region       = "eu-west-2"
    use_lockfile = true
    encrypt      = true
  }
}