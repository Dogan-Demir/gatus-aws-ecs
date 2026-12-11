resource "aws_acm_certificate" "gatus_cert" {
  domain_name       = var.domain_name
  validation_method = "DNS"

  lifecycle {
    create_before_destroy = true
  }
}


locals {
  validation = one(aws_acm_certificate.gatus_cert.domain_validation_options)
}

resource "aws_route53_record" "gatus_dns_record" {

  zone_id         = var.route53_zone_id
  name            = local.validation.resource_record_name
  type            = local.validation.resource_record_type
  records         = [local.validation.resource_record_value]
  ttl             = 60
  allow_overwrite = true
}

resource "aws_acm_certificate_validation" "gatus_cert" {
  certificate_arn = aws_acm_certificate.gatus_cert.arn

  validation_record_fqdns = [aws_route53_record.gatus_dns_record.fqdn]
}
