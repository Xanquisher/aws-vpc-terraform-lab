# Lesson 2: Terraform: infrastructure as code

## Scenario
Clicking in the AWS console works once. A team needs the environment to be **repeatable, reviewable and deletable**. Terraform describes the infrastructure in files; `terraform apply` makes AWS match them; `terraform destroy` removes everything.

## Concept
- **Declarative:** you describe the end state, Terraform works out the steps.
- **Provider:** the plugin that talks to an API (here `hashicorp/aws`, version pinned in `versions.tf`).
- **Resource / data source:** a resource is something Terraform creates (`aws_vpc`); a data source only reads (`aws_availability_zones`, the latest AMI via SSM).
- **Variables and outputs:** inputs (`variables.tf`, your values in `terraform.tfvars`) and results (`outputs.tf`).
- **Modules:** reusable folders. This repo has `modules/network` (VPC) and `modules/app` (load balancer, servers). The root `main.tf` wires them together.
- **State:** Terraform's record of what it created. It maps your code to real resources, may contain sensitive values, and must never be committed (`.gitignore` blocks it). Teams keep state in a remote, locked, encrypted place (S3 with locking).
- **Plan before apply:** `terraform plan` shows exactly what would change. Reading the plan is the review step.
- **Idempotent:** applying twice changes nothing the second time.

## Do it (nothing here touches AWS)
```bash
terraform version
terraform init -backend=false           # downloads the AWS provider into .terraform/
terraform fmt -recursive -check         # code style
terraform validate                      # syntax and internal consistency
```
Read, in this order: `versions.tf`, `variables.tf` (look at the `validation` blocks that refuse `0.0.0.0/0` for SSH), `main.tf`, `modules/network/main.tf`, then `modules/app/main.tf`. For every resource ask: what does it connect to, and what would break if it were missing?

Find in the code:
- where the subnets' CIDRs come from (`cidrsubnet`)
- where a security group references another security group
- where IMDSv2 is enforced and why (`http_tokens = "required"`)
- where encryption at rest is switched on

## Break it / fix it
1. In `terraform.tfvars` (copy from the `.example`), set `admin_cidr = "0.0.0.0/0"` and run `terraform validate`/`plan`: the validation error stops you. That is a guardrail written as code.
2. Delete a closing brace in any `.tf` file, run `terraform validate`, read the error with its line number, fix it.
3. Rename a variable in `variables.tf` without updating `main.tf`; read the error.

## Check yourself
1. What is the difference between `plan` and `apply`?
2. Why must the state file never be committed?
3. What does "declarative" mean here?
4. Why is the AMI looked up (data source) instead of pasted as an ID?
5. What is a module and why use one?

## Your turn
Add a `tags` entry in your `terraform.tfvars` (for example `owner = "your-name"`) and find in `main.tf` how it reaches every resource (`default_tags`).
