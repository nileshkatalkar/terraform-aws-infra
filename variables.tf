variable "aws_region" {
  description = "AWS region to deploy into"
  type        = string
  default     = "ap-south-1" # Mumbai
}

variable "project_name" {
  description = "Lowercase name used to name and tag resources"
  type        = string
  default     = "devops-lab"

  validation {
    condition     = can(regex("^[a-z0-9-]+$", var.project_name))
    error_message = "project_name must contain only lowercase letters, numbers, and hyphens (it is used in the S3 bucket name)."
  }
}

variable "vpc_cidr" {
  description = "CIDR block for the VPC"
  type        = string
  default     = "10.0.0.0/16"
}

variable "public_subnet_cidr" {
  description = "CIDR block for the public subnet"
  type        = string
  default     = "10.0.1.0/24"
}

variable "instance_type" {
  description = "EC2 instance type. Check which types are Free Tier eligible for your account."
  type        = string
  default     = "t3.micro"
}

variable "docker_image" {
  description = "Docker image to run on the instance (must be public on Docker Hub)"
  type        = string
  default     = "nileshkatalkar/jenkins-flask-app:latest"
}

variable "ssh_cidr" {
  description = "Optional list of CIDR blocks allowed to SSH, for example [\"203.0.113.25/32\"]. Empty means SSH is closed."
  type        = list(string)
  default     = []
}

variable "key_name" {
  description = "Optional name of an existing EC2 key pair, needed only if you open SSH"
  type        = string
  default     = null
}
