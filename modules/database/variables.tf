variable "name_prefix" { type = string }
variable "db_subnet_ids" { type = list(string) }
variable "security_group_ids" { type = list(string) }
variable "instance_class" { type = string }
variable "allocated_storage" { type = number }
variable "db_name" { type = string }
variable "db_username" { type = string }
variable "multi_az" { type = bool }

variable "skip_final_snapshot" {
  description = "true makes `terraform destroy` easy for a test. Set false in real production."
  type        = bool
  default     = true
}
