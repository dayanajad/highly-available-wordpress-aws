variable "project_name" {
  description = "Short name used as a prefix for all resource names."
  type        = string
  default     = "freight-web"
}

variable "environment" {
  description = "Environment name (dev, staging, prod)."
  type        = string
  default     = "prod"
}

variable "aws_region" {
  description = "Main AWS region for the stack."
  type        = string
  default     = "ap-southeast-1"
}

# ---------- Networking ----------
variable "vpc_cidr" {
  description = "CIDR block of the VPC."
  type        = string
  default     = "10.0.0.0/16"
}

variable "azs" {
  description = "Availability Zones to spread subnets across (at least 2 for the ALB and RDS)."
  type        = list(string)
  default     = ["ap-southeast-1a", "ap-southeast-1b"]
}

variable "public_subnet_cidrs" {
  description = "One CIDR per AZ for public subnets (ALB, NAT gateway)."
  type        = list(string)
  default     = ["10.0.0.0/24", "10.0.1.0/24"]
}

variable "app_subnet_cidrs" {
  description = "One CIDR per AZ for private application subnets (EC2 / WordPress)."
  type        = list(string)
  default     = ["10.0.10.0/24", "10.0.11.0/24"]
}

variable "db_subnet_cidrs" {
  description = "One CIDR per AZ for private database subnets (RDS)."
  type        = list(string)
  default     = ["10.0.20.0/24", "10.0.21.0/24"]
}

# ---------- Compute ----------
variable "instance_type" {
  description = "EC2 instance type for WordPress. t3.small (2 vCPU, 2 GiB, burstable) suits a light company marketing site; t3.micro (1 GiB) is too tight for Apache + PHP-FPM."
  type        = string
  default     = "t3.small"
}

variable "asg_min_size" {
  description = "Minimum number of WordPress servers (2 or more, so one failure does not take the site down)."
  type        = number
  default     = 2
}

variable "asg_max_size" {
  description = "Maximum number of WordPress servers (requirement: 4)."
  type        = number
  default     = 4
}

variable "asg_desired_capacity" {
  description = "Starting number of WordPress servers."
  type        = number
  default     = 2
}

variable "scale_up_cpu_threshold" {
  description = "Average CPU % above which the ASG scales out (requirement: 80)."
  type        = number
  default     = 80
}

variable "scale_down_cpu_threshold" {
  description = "Average CPU % below which the ASG scales in (requirement: 40)."
  type        = number
  default     = 40
}

variable "scaling_window_minutes" {
  description = "How long CPU must stay beyond the threshold before scaling (requirement: 30). Must be a multiple of 5."
  type        = number
  default     = 30
}

# ---------- Database ----------
variable "db_instance_class" {
  description = "RDS instance class. db.t3.small (2 vCPU, 2 GiB, burstable) assumes light traffic; scale up if load grows."
  type        = string
  default     = "db.t3.small"
}

variable "db_allocated_storage" {
  description = "RDS storage in GiB."
  type        = number
  default     = 20
}

variable "db_name" {
  description = "Name of the WordPress database."
  type        = string
  default     = "wordpress"
}

variable "db_username" {
  description = "RDS master username. The password is generated and stored in Secrets Manager by RDS."
  type        = string
  default     = "wpadmin"
}

variable "db_multi_az" {
  description = "Run a standby RDS instance in a second AZ (automatic failover, higher cost)."
  type        = bool
  default     = true
}

# ---------- DNS / HTTPS ----------
variable "domain_name" {
  description = "Your registered domain, e.g. example-freight.com. The site will be www.<domain_name>."
  type        = string
}

variable "route53_zone_id" {
  description = "ID of the Route 53 hosted zone for domain_name. Used for DNS records and certificate validation."
  type        = string
}
