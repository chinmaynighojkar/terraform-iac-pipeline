variable "project_name" {
  description = "Name used to prefix resources"
  type        = string
}

variable "environment" {
  description = "Environment name (dev, staging, prod)"
  type        = string
}

variable "vpc_id" {
  description = "VPC to create the security group in"
  type        = string
}

variable "allowed_cidr" {
  description = "CIDR block allowed to reach SSH and Jupyter"
  type        = string
}
