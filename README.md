# AWS VPC Terraform Lab: a production-style web tier

Terraform code for a two-AZ AWS environment: a VPC with public and private subnets, an internet gateway and NAT, an Application Load Balancer, an Auto Scaling group of app servers in private subnets, a bastion host, chained least-privilege security groups, VPC flow logs, scaling policy and CloudWatch alarms. It is tested offline without an AWS account (security scan plus a real apply and destroy against a mock AWS API), and five lessons take you from the network design to a real deployment.

```mermaid
flowchart TB
    Internet((Internet))
    subgraph VPC["VPC 10.20.0.0/16  (2 Availability Zones)"]
      IGW[Internet gateway]
      subgraph Public["Public subnets"]
        ALB["Application Load Balancer<br/>HTTP 80 (HTTPS optional)"]
        Bastion["Bastion host<br/>SSH from admin IP only"]
        NAT["NAT gateway"]
      end
      subgraph Private["Private subnets"]
        ASG["Auto Scaling group<br/>2-4 app servers<br/>Docker, no public IP"]
      end
      Logs["VPC flow logs -> CloudWatch"]
      Alarms["CloudWatch alarms -> SNS (encrypted)"]
    end
    Internet --> IGW --> ALB
    Internet -- "SSH 22 (your IP only)" --> Bastion
    ALB -- "HTTP 80 (from ALB SG only)" --> ASG
    Bastion -- "SSH 22" --> ASG
    ASG -- "outbound only" --> NAT --> IGW
    ASG -. "CPU target 50%" .-> ASG
```

## Problem / scenario
A company needs a web application reachable from the internet whose servers are never directly exposed, that survives the loss of a data center, repairs and scales itself, and can be created and destroyed from code. This project is that environment, with the testing and guardrails a team would expect around infrastructure code.

## What this project contains
| Part | Where | What it shows |
|---|---|---|
| Network | `modules/network` | VPC, subnets carved with `cidrsubnet()`, IGW, NAT (optional), route tables, locked-down default SG, flow logs |
| Application tier | `modules/app` | ALB, target group with health checks, Auto Scaling group, target-tracking scaling, launch template, bastion, IAM instance profile |
| Security | SGs, launch template | SG-to-SG rules, SSH only from one IP and only through the bastion, IMDSv2 only, encrypted volumes, KMS-encrypted alert topic, input validation that refuses `0.0.0.0/0` for SSH |
| Observability | `modules/app` | Flow logs, unhealthy-host and 5xx alarms, SNS notifications |
| Guardrails | `variables.tf` | Validation blocks, default tags on every resource |
| Offline testing | `scripts/test-with-moto.sh` | fmt, validate, real apply/idempotency/destroy against the moto mock |
| Security scan | Trivy | Static scan: 0 findings, with justified exceptions written next to the code |
| Lessons | `lessons/01..05` | AWS network concepts, Terraform, offline testing, real deployment, hardening and next steps |

## How to reproduce
**Offline (no AWS account, no cost):** needs Docker and Terraform 1.6+.
```bash
git clone https://github.com/Xanquisher/aws-vpc-terraform-lab.git
cd aws-vpc-terraform-lab
bash scripts/test-with-moto.sh                       # starts the moto mock, applies, checks, destroys
docker run --rm -v "$PWD":/src aquasec/trivy:latest config /src     # static security scan
```

**On real AWS** (a KodeKloud AWS playground or your own account): follow [lessons/04-deploy-for-real.md](lessons/04-deploy-for-real.md). In short:
```bash
cp terraform.tfvars.example terraform.tfvars        # set admin_cidr (your IP /32) and ssh_public_key
terraform init && terraform plan -out=tfplan && terraform apply tfplan
curl http://$(terraform output -raw alb_dns_name)/  # after 3-5 minutes
terraform destroy                                   # always, when finished
```
Credentials come from environment variables only, never from files in this repo. **Cost:** about 0.07 USD per hour with the NAT gateway and load balancer, plus three t3.micro instances; destroy when you are done.

## Results / verification
What was actually run (no AWS account involved):

```
bash scripts/test-with-moto.sh      11 passed, 0 failed
  terraform fmt clean, init, validate
  terraform apply against the moto mock API: succeeds, 49 resources in state
  outputs present (load balancer DNS name, bastion public IP), 2 public + 2 private subnets
  a second plan adds and destroys nothing
  terraform destroy: succeeds, state is empty

Trivy static scan                   0 findings (MEDIUM, HIGH, CRITICAL)
  fixed: optional HTTPS with redirect, KMS-encrypted alert topic
  accepted, each with a written reason next to the code: public load balancer, outbound 80/443 for
  package installs (3 rules), plain HTTP when no certificate is supplied, default log-group encryption
```

The mock cannot prove runtime behaviour: instances starting, health checks passing, the NAT path, scaling, and a plan that is completely empty on a second run (the mock reports 7 harmless in-place differences, see `docs/troubleshooting.md`). Lesson 4 is how to confirm those on real AWS, and this README will be updated with the outcome.

## What I learned
- A mock AWS (moto) is a cheap way to test that Terraform code is valid and its parts fit together, and it found real issues: a managed IAM policy that the mock does not contain, an invalid placeholder SSH key, and an Auto Scaling group that waits 10 minutes for health checks that a mock can never pass.
- Security scanning found five issues on the first pass. Fixed: optional HTTPS with redirect, an encrypted alert topic (using its own KMS key, because CloudWatch cannot publish to a topic encrypted with the AWS-managed key). Accepted with written justification: public load balancer, outbound 80/443 for package installs, plain HTTP when no domain exists, default log-group encryption.
- Input validation can be a security control: the variable for the SSH source refuses `0.0.0.0/0`.
- Looking up the AMI through the public SSM parameter avoids hard-coded AMI IDs that go stale.

## Not covered / honest limits
- **Not yet applied on real AWS.** Everything above is validated, scanned and applied against a mock. The real behaviour of instances, health checks, the NAT path and scaling is described in lesson 4 for you to verify. Treat anything not confirmed there as untested.
- The app servers run a public demo container (`nginxdemos/hello`), not the shop application from the Docker and Kubernetes project. Deploying that app (ECR plus ECS or EKS) is a next step.
- One NAT gateway (cost), local Terraform state (no S3 backend), no WAF, no HTTPS unless you supply a certificate, SSH keys instead of Session Manager only.
- No multi-environment layout or CI pipeline for Terraform.

## Notes
The code is tested by the scripts above and validated against a mock AWS, not a real account. All IP addresses and account details in examples are placeholders.

## License
MIT. See [LICENSE](LICENSE).
