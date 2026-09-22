output "certificate_arn" {
  value = aws_acm_certificate_validation.name.certificate_arn
}
output "resource_validation_options" {
  value = aws_acm_certificate.gatus-cert.domain_validation_options
}