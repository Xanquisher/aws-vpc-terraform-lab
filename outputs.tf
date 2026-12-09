output "alb_dns_name" {
  description = "Open this in a browser (http://...) once the instances are healthy (about 3-5 minutes)."
  value       = module.app.alb_dns_name
}

output "bastion_public_ip" {
  description = "SSH to the bastion: ssh -i <your private key> ec2-user@<this IP>"
  value       = module.app.bastion_public_ip
}

output "vpc_id" {
  value = module.network.vpc_id
}

output "public_subnet_ids" {
  value = module.network.public_subnet_ids
}

output "private_subnet_ids" {
  value = module.network.private_subnet_ids
}
