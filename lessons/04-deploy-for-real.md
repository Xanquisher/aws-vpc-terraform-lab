# Lesson 4: Deploy on real AWS (KodeKloud playground or your own account)

> **Status of this project:** the Terraform has been validated, security-scanned and applied/destroyed against a mock AWS API (Lesson 3). It had **not yet been applied on real AWS** when this lesson was written. This lesson is how you do that, and what to check. If something differs from what is described, that is a finding: record it in `docs/troubleshooting.md`.

## Scenario
Time to prove it on the real cloud: build the environment, open the website, log in through the bastion, break a server and watch AWS repair it, then destroy everything so it stops costing money.

## Before you start
- **Cost:** with the NAT gateway on, roughly 0.045 USD/hour for NAT, about 0.0225 USD/hour for the load balancer, plus t3.micro instances (3 of them, free-tier eligible in the first 12 months on a personal account). A few hours is typically well under 1-2 USD. **Always run `terraform destroy` when you finish.** Set a billing alert in your own account.
- **KodeKloud playground:** start an AWS playground, copy the temporary access key, secret and session token it gives you. Playground limits (allowed regions and services, time limits, instance types) can differ from a normal account. If it refuses something, adjust: for example a different `region`, `enable_nat_gateway = false`, or `instance_type`. Write what you changed in `docs/troubleshooting.md`. Do not paste credentials into any file; use environment variables only.
- A personal account: use an IAM user with limited rights, never the root user.

## Do it
```bash
# 1. credentials, in this terminal only (never in files)
export AWS_ACCESS_KEY_ID=...  AWS_SECRET_ACCESS_KEY=...  AWS_SESSION_TOKEN=...   # (token only for temporary credentials)
export AWS_REGION=us-east-1
aws sts get-caller-identity            # proves who you are (or: use the playground's shell)

# 2. your values
cp terraform.tfvars.example terraform.tfvars
curl -s https://checkip.amazonaws.com  # your public IP -> admin_cidr = "x.x.x.x/32"
ssh-keygen -t ed25519 -f ~/.ssh/shoplab -N ""   # then paste ~/.ssh/shoplab.pub into ssh_public_key
$EDITOR terraform.tfvars

# 3. plan, READ it, apply
terraform init
terraform plan -out=tfplan             # review: about 50 resources to add, nothing to change or destroy
terraform apply tfplan                 # about 3-5 minutes (the NAT gateway and load balancer take longest)
terraform output
```

## Verify
```bash
ALB=$(terraform output -raw alb_dns_name)
curl -s http://$ALB/                    # wait 3-5 minutes after apply: first 502/503 while servers boot and pass health checks
for i in 1 2 3 4 5 6; do curl -s http://$ALB/ | grep -i "server name"; done     # the name changes: load balancing across AZs
BASTION=$(terraform output -raw bastion_public_ip)
ssh -i ~/.ssh/shoplab ec2-user@$BASTION           # only works from your admin_cidr
```
Reach an app server through the bastion (find its private IP in the console, EC2 -> Instances, or `aws ec2 describe-instances`):
```bash
ssh -i ~/.ssh/shoplab -J ec2-user@$BASTION ec2-user@<private-ip>
docker ps                               # the demo container
curl -s ifconfig.me                     # the NAT gateway's address: servers reach the internet through it
```

## Break it / fix it
1. **Self-healing:** terminate one app instance in the console. Watch the ASG launch a replacement and the load balancer keep serving from the other. How long until the group is back to 2 healthy servers?
2. **Health check:** on an app server run `sudo docker stop hello`. The load balancer marks it unhealthy and, because the ASG uses the ELB health check, replaces it. Watch the Target Group health in the console.
3. **Security group:** remove the load balancer's rule to the app servers in the console; the site breaks (502/504). Re-run `terraform plan` and notice Terraform wants to put it back: **drift detection**. `terraform apply` repairs it.
4. **Scaling:** generate CPU load on both app servers (for example `yes > /dev/null &` several times) and watch the ASG add instances (this can take several minutes). Stop the load and watch it scale back in.

## Clean up (do not skip)
```bash
terraform destroy
```
Then check in the console that nothing is left: VPC, NAT gateways, Elastic IPs and load balancers are the ones that keep costing money.

## Check yourself
1. Why does the site return 502/503 for the first minutes?
2. What proves the private servers are not directly reachable from the internet?
3. What does `terraform plan` show after you changed a security group in the console, and why is that useful?
4. Which resources keep costing money after you forget to destroy?

## Your turn
Record in `docs/learning-log.md`: the time from `terraform apply` to the first successful `curl`, and the time the ASG took to replace a terminated instance.
