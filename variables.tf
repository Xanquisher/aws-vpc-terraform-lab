variable "region" {
  description = "AWS region to deploy into."
  type        = string
  default     = "us-east-1"
}

variable "name" {
  description = "Name prefix for every resource (keep it short, lowercase)."
  type        = string
  default     = "shoplab"
}

variable "vpc_cidr" {
  description = "CIDR block for the VPC."
  type        = string
  default     = "10.20.0.0/16"
}

variable "az_count" {
  description = "How many Availability Zones to spread over (2 or 3)."
  type        = number
  default     = 2
  validation {
    condition     = var.az_count >= 2 && var.az_count <= 3
    error_message = "Use 2 or 3 AZs so the design survives the loss of one."
  }
}

variable "admin_cidr" {
  description = "The ONLY address range allowed to SSH to the bastion, for example your public IP as 203.0.113.10/32."
  type        = string
  validation {
    condition     = var.admin_cidr != "0.0.0.0/0"
    error_message = "Do not open SSH to the whole internet. Use your own IP, for example 203.0.113.10/32."
  }
}

variable "ssh_public_key" {
  description = "Contents of your SSH PUBLIC key (for example ~/.ssh/id_ed25519.pub). Never put a private key here."
  type        = string
}

variable "enable_nat_gateway" {
  description = "Give private instances outbound internet through one NAT gateway (about 0.045 USD/hour plus data). Set false to save money; private instances then cannot download packages."
  type        = bool
  default     = true
}

variable "instance_type" {
  description = "Instance type for the bastion and the app servers."
  type        = string
  default     = "t3.micro"
}

variable "app_min_size" {
  type    = number
  default = 2
}

variable "app_max_size" {
  type    = number
  default = 4
}

variable "alarm_email" {
  description = "Optional e-mail address for alarm notifications (you must confirm the subscription). Leave empty to skip."
  type        = string
  default     = ""
}

variable "enable_session_manager" {
  description = "Attach the AWS managed policy that lets instances be reached with Session Manager (SSH-less access). Keep true on real AWS."
  type        = bool
  default     = true
}

variable "certificate_arn" {
  description = "Optional ARN of an ACM certificate. If set, the load balancer serves HTTPS on 443 and redirects HTTP to HTTPS. Leave empty for the plain-HTTP lab (no domain name needed)."
  type        = string
  default     = ""
}

variable "asg_wait_for_capacity" {
  description = "How long Terraform waits for app servers to pass load-balancer health checks before finishing (for example 10m). Use 0 to not wait (used by the mock test)."
  type        = string
  default     = "10m"
}

variable "tags" {
  description = "Extra tags applied to everything."
  type        = map(string)
  default     = {}
}
