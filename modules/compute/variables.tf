variable "name_prefix" { type = string }
variable "aws_region" { type = string }
variable "vpc_id" { type = string }
variable "public_subnet_ids" { type = list(string) }
variable "app_subnet_ids" { type = list(string) }
variable "alb_sg_id" { type = string }
variable "app_sg_id" { type = string }
variable "instance_profile_name" { type = string }
variable "alb_certificate_arn" { type = string }

variable "origin_verify_secret" {
  type      = string
  sensitive = true
}

variable "instance_type" { type = string }
variable "asg_min_size" { type = number }
variable "asg_max_size" { type = number }
variable "asg_desired_capacity" { type = number }
variable "scale_up_cpu_threshold" { type = number }
variable "scale_down_cpu_threshold" { type = number }

variable "scaling_window_minutes" {
  description = "Minutes CPU must stay past the threshold. Alarm period is 5 min, so this must be a multiple of 5."
  type        = number

  validation {
    condition     = var.scaling_window_minutes % 5 == 0 && var.scaling_window_minutes >= 5
    error_message = "scaling_window_minutes must be a multiple of 5."
  }
}

variable "db_host" {
  description = "RDS endpoint address that WordPress connects to."
  type        = string
}

variable "db_name" {
  description = "Name of the WordPress database."
  type        = string
}

variable "db_secret_arn" {
  description = "ARN of the Secrets Manager secret holding the database username and password."
  type        = string
}

variable "wp_salts_secret_arn" {
  description = "ARN of the Secrets Manager secret holding the shared WordPress keys and salts."
  type        = string
}

variable "site_url" {
  description = "Public address of the site (https://www.<domain>), written into wp-config.php."
  type        = string
}
