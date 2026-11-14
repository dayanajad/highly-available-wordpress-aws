output "website_url" {
  description = "Public address of the website."
  value       = "https://${local.site_domain}"
}

output "cloudfront_domain_name" {
  description = "CloudFront distribution domain."
  value       = module.cdn.distribution_domain_name
}

output "alb_dns_name" {
  description = "DNS name of the Application Load Balancer."
  value       = module.compute.alb_dns_name
}

output "autoscaling_group_name" {
  description = "Name of the WordPress Auto Scaling Group."
  value       = module.compute.asg_name
}

output "rds_endpoint" {
  description = "RDS MySQL hostname (private, reachable only from the app tier)."
  value       = module.database.address
}

output "db_secret_arn" {
  description = "Secrets Manager secret that holds the database password."
  value       = module.database.master_secret_arn
}

output "vpc_id" {
  description = "ID of the VPC."
  value       = module.network.vpc_id
}
