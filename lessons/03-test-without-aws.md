# Lesson 3: Test infrastructure code without an AWS account

## Scenario
Infrastructure code deserves the same testing discipline as application code, and it should be testable without spending money or needing credentials. You will test this project three ways, none of which touch real AWS.

## Concept
- **Static checks:** `terraform fmt` and `terraform validate`: syntax and wiring.
- **Security scanning:** **Trivy** reads the Terraform and flags risky settings (open firewalls, unencrypted data) *before* anything is created.
- **Mock apply:** **moto** is an open-source server that imitates the AWS API. Terraform can create the whole stack against it, proving the code is valid and the resources fit together, and then destroy it. It is **not** AWS: it does not run instances or load balancers, so it cannot prove they work.

## Do it
```bash
bash scripts/test-with-moto.sh      # fmt, init, validate, a REAL apply against the mock, outputs, idempotency, destroy
```
Expected: every line PASS. Then the security scan:
```bash
docker run --rm -v "$PWD":/src aquasec/trivy:latest config --severity MEDIUM,HIGH,CRITICAL /src
```
Read each finding. For each one decide: **fix it**, or **accept it with a written reason**. In this repo the accepted ones carry a `#trivy:ignore:` comment with the justification next to the code (for example, the lab has no domain name or certificate, so HTTPS is optional). Real teams make the same decision and keep a record of it.

What the mock test caught while this project was being built: moto does not contain the AWS-managed policy `AmazonSSMManagedInstanceCore`, so that attachment failed. The project now has an explicit variable (`enable_session_manager`) and the test turns it off. The test also needed a *valid* SSH key, not a placeholder string; the script generates a throwaway one.

## Break it / fix it
1. Add an SSH rule open to `0.0.0.0/0` to the bastion security group and run Trivy again: it flags it as CRITICAL. Remove it.
2. Remove `encrypted = true` from a volume and run Trivy: a finding appears. Restore it.
3. In `test-with-moto.sh`, comment out the destroy and look at what the mock created: `curl -s localhost:5000/moto-api/data.json | head`.

## Check yourself
1. What can a mock apply prove, and what can it not?
2. Why scan infrastructure code before applying it?
3. When is it acceptable to ignore a scanner finding?
4. Why does the test generate a throwaway SSH key?

## Your turn
Add a CloudWatch alarm of your own to `modules/app/main.tf` (for example on the ASG's CPU), then run the mock test and the scan again to prove you did not break or weaken anything.
