resource "aws_acm_certificate" "gatus-cert" {
  domain_name       = var.domain_name
  validation_method = "DNS"
  lifecycle {
    create_before_destroy = true
  }
}
resource "aws_acm_certificate_validation" "name" {
  certificate_arn = aws_acm_certificate.gatus-cert.arn
  validation_record_fqdns = [
    cloudflare_dns_record.gatus_dns_record.name
  ]
}

resource "cloudflare_dns_record" "gatus_dns_record" {
  zone_id = var.cloudflare_zone_id
  type    = one(aws_acm_certificate.gatus-cert.domain_validation_options).resource_record_type
  ttl     = 3600

  name    = one(aws_acm_certificate.gatus-cert.domain_validation_options).resource_record_name
  content = one(aws_acm_certificate.gatus-cert.domain_validation_options).resource_record_value
  proxied = false

}