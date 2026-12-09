provider "aws" {
  region = var.region

  # Every resource gets these tags automatically: who owns it and how to find it for clean-up.
  default_tags {
    tags = merge({
      Project     = var.name
      ManagedBy   = "terraform"
      Environment = "lab"
    }, var.tags)
  }
}

data "aws_availability_zones" "available" {
  state = "available"
}

locals {
  azs = slice(data.aws_availability_zones.available.names, 0, var.az_count)
}

module "network" {
  source = "./modules/network"

  name               = var.name
  vpc_cidr           = var.vpc_cidr
  azs                = local.azs
  enable_nat_gateway = var.enable_nat_gateway
}

module "app" {
  source = "./modules/app"

  name               = var.name
  vpc_id             = module.network.vpc_id
  public_subnet_ids  = module.network.public_subnet_ids
  private_subnet_ids = module.network.private_subnet_ids
  admin_cidr         = var.admin_cidr
  ssh_public_key     = var.ssh_public_key
  instance_type      = var.instance_type
  min_size           = var.app_min_size
  max_size           = var.app_max_size
  alarm_email        = var.alarm_email
  enable_ssm         = var.enable_session_manager
  certificate_arn    = var.certificate_arn
  wait_for_capacity  = var.asg_wait_for_capacity

  # The app servers need a route to the internet (via NAT) to install Docker, so wait for it.
  depends_on = [module.network]
}
