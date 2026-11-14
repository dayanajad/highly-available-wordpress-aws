locals {
  name_prefix   = "${var.project_name}-${var.environment}"
  site_domain   = "www.${var.domain_name}"    # what visitors type; served by CloudFront
  origin_domain = "origin.${var.domain_name}" # the ALB; only CloudFront should use it

  wp_salt_keys = toset([
    "AUTH_KEY", "SECURE_AUTH_KEY", "LOGGED_IN_KEY", "NONCE_KEY",
    "AUTH_SALT", "SECURE_AUTH_SALT", "LOGGED_IN_SALT", "NONCE_SALT",
  ])
}

# Shared secret sent by CloudFront as a header; the ALB forwards only requests that carry it.
resource "random_password" "origin_verify" {
  length  = 32
  special = false
}

# WordPress login keys and salts, generated once and shared by every server.
# If each server made its own, a login on one server would be rejected by the others.
resource "random_password" "wp_salt" {
  for_each = local.wp_salt_keys
  length   = 64
  special  = false
}

resource "aws_secretsmanager_secret" "wp_salts" {
  name_prefix = "${local.name_prefix}-wp-salts-"
}

resource "aws_secretsmanager_secret_version" "wp_salts" {
  secret_id     = aws_secretsmanager_secret.wp_salts.id
  secret_string = jsonencode({ for key, pw in random_password.wp_salt : key => pw.result })
}

module "network" {
  source = "./modules/network"

  name_prefix         = local.name_prefix
  vpc_cidr            = var.vpc_cidr
  azs                 = var.azs
  public_subnet_cidrs = var.public_subnet_cidrs
  app_subnet_cidrs    = var.app_subnet_cidrs
  db_subnet_cidrs     = var.db_subnet_cidrs
}

module "security" {
  source = "./modules/security"

  name_prefix         = local.name_prefix
  vpc_id              = module.network.vpc_id
  public_subnet_ids   = module.network.public_subnet_ids
  app_subnet_ids      = module.network.app_subnet_ids
  db_subnet_ids       = module.network.db_subnet_ids
  public_subnet_cidrs = var.public_subnet_cidrs
  app_subnet_cidrs    = var.app_subnet_cidrs
  db_subnet_cidrs     = var.db_subnet_cidrs
}

module "database" {
  source = "./modules/database"

  name_prefix        = local.name_prefix
  db_subnet_ids      = module.network.db_subnet_ids
  security_group_ids = [module.security.db_sg_id]
  instance_class     = var.db_instance_class
  allocated_storage  = var.db_allocated_storage
  db_name            = var.db_name
  db_username        = var.db_username
  multi_az           = var.db_multi_az
}

module "iam" {
  source = "./modules/iam"

  name_prefix         = local.name_prefix
  db_secret_arn       = module.database.master_secret_arn
  wp_salts_secret_arn = aws_secretsmanager_secret_version.wp_salts.arn
}

# Two certificates: one in us-east-1 for CloudFront, one in the main region for the ALB.
module "certificates" {
  source = "./modules/certificates"

  providers = {
    aws           = aws
    aws.us_east_1 = aws.us_east_1
  }

  site_domain     = local.site_domain
  origin_domain   = local.origin_domain
  route53_zone_id = var.route53_zone_id
}

module "compute" {
  source = "./modules/compute"

  name_prefix              = local.name_prefix
  aws_region               = var.aws_region
  vpc_id                   = module.network.vpc_id
  public_subnet_ids        = module.network.public_subnet_ids
  app_subnet_ids           = module.network.app_subnet_ids
  alb_sg_id                = module.security.alb_sg_id
  app_sg_id                = module.security.app_sg_id
  instance_profile_name    = module.iam.instance_profile_name
  alb_certificate_arn      = module.certificates.alb_certificate_arn
  origin_verify_secret     = random_password.origin_verify.result
  instance_type            = var.instance_type
  asg_min_size             = var.asg_min_size
  asg_max_size             = var.asg_max_size
  asg_desired_capacity     = var.asg_desired_capacity
  scale_up_cpu_threshold   = var.scale_up_cpu_threshold
  scale_down_cpu_threshold = var.scale_down_cpu_threshold
  scaling_window_minutes   = var.scaling_window_minutes
  db_host                  = module.database.address
  db_name                  = var.db_name
  db_secret_arn            = module.database.master_secret_arn
  wp_salts_secret_arn      = aws_secretsmanager_secret_version.wp_salts.arn
  site_url                 = "https://${local.site_domain}"
}

module "cdn" {
  source = "./modules/cdn"

  name_prefix            = local.name_prefix
  site_domain            = local.site_domain
  origin_domain          = local.origin_domain
  route53_zone_id        = var.route53_zone_id
  cloudfront_certificate = module.certificates.cloudfront_certificate_arn
  alb_dns_name           = module.compute.alb_dns_name
  alb_zone_id            = module.compute.alb_zone_id
  origin_verify_secret   = random_password.origin_verify.result
}
