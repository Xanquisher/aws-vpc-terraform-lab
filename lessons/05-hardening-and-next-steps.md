# Lesson 5: Hardening, costs and next steps

## What the project already does
IMDSv2 only, encrypted volumes, no public IPs on app servers, SSH only from one address through a bastion, least-privilege security groups chained tier to tier, default security group locked down, flow logs, alarms, an input validation that refuses open SSH, and default tags on every resource.

## What a production version would add (honest gaps)
| Gap | What to add |
|---|---|
| HTTP only | HTTPS: ACM certificate and a Route 53 domain. The module supports an HTTPS listener with redirect once you pass `certificate_arn` |
| One NAT gateway | One per AZ (resilience), or VPC endpoints to avoid the NAT for AWS services |
| State is local | Remote state in S3 with locking and encryption; separate state per environment |
| SSH keys | Session Manager only, with SSH disabled entirely |
| Wide egress (80/443 to anywhere) | A proxy, firewall, or VPC endpoints; allow-lists |
| No WAF, no Shield | AWS WAF on the load balancer |
| Plain ALB logs off | Access logs to an S3 bucket |
| Not in a pipeline | `terraform plan` on every pull request, apply after review, with the Trivy scan as a gate |

## Where this connects to the other projects
- The **Docker and Kubernetes lab** runs the same kind of application. Moving it to AWS means pushing the images to ECR and running them on EKS or ECS behind this ALB. This project does **not** do that; it deploys a demo container to prove the network, load balancing and scaling.
- The **Linux lab**'s Ansible baseline could be applied to the bastion and app servers.

## Your turn
Pick one row of the table above, implement it in a branch, test it with `scripts/test-with-moto.sh` and Trivy, and describe the change in `docs/learning-log.md`.
