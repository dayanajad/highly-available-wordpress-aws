variable "name_prefix" { type = string }
variable "site_domain" { type = string }
variable "origin_domain" { type = string }
variable "route53_zone_id" { type = string }
variable "cloudfront_certificate" { type = string }
variable "alb_dns_name" { type = string }
variable "alb_zone_id" { type = string }

variable "origin_verify_secret" {
  type      = string
  sensitive = true
}
