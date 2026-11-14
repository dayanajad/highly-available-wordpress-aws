# Reference the validation resource so dependents wait until the certificate is issued.
output "alb_certificate_arn" { value = aws_acm_certificate_validation.alb.certificate_arn }
output "cloudfront_certificate_arn" { value = aws_acm_certificate_validation.cloudfront.certificate_arn }
