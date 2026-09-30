resource "aws_acm_certificate" "gatus-cert" {
  domain_name       = var.domain_name
  validation_method = "DNS"

  lifecycle {
    create_before_destroy = true
  }
}

resource "aws_route53_record" "gatus_dns_record" {
  zone_id = var.route53_zone_id

  name = one(
    aws_acm_certificate.gatus-cert.domain_validation_options
  ).resource_record_name

  type = one(
    aws_acm_certificate.gatus-cert.domain_validation_options
  ).resource_record_type

  records = [
    one(
      aws_acm_certificate.gatus-cert.domain_validation_options
    ).resource_record_value
  ]

  ttl = 3600
}

resource "aws_acm_certificate_validation" "name" {
  certificate_arn = aws_acm_certificate.gatus-cert.arn

  validation_record_fqdns = [
    trimsuffix(aws_route53_record.gatus_dns_record.fqdn, ".")
  ]
}
