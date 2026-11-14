variable "name_prefix" { type = string }

variable "db_secret_arn" {
  description = "ARN of the database password secret the instances may read."
  type        = string
}

variable "wp_salts_secret_arn" {
  description = "ARN of the WordPress keys-and-salts secret the instances may read."
  type        = string
}
