# Troubleshooting log

## Mock apply: "Policy arn:aws:iam::aws:policy/AmazonSSMManagedInstanceCore does not exist"
moto does not ship every AWS-managed policy. The attachment is controlled by `enable_session_manager` (default `true` on real AWS); the mock test sets it to `false`.

## Mock apply: "Key is not in valid OpenSSH public key format"
A placeholder string is not a key. `scripts/test-with-moto.sh` generates a throwaway ed25519 key with `ssh-keygen`.

## Mock apply never finishes (the Auto Scaling group)
Terraform waits `wait_for_capacity_timeout` (default 10 minutes) for instances to be healthy in the target group. A mock never reports them healthy. Variable `asg_wait_for_capacity` (default `10m`, correct for real AWS) is set to `0` by the mock test.

## Second plan against the mock shows 7 in-place updates
Only the mock is imprecise: it does not keep rule descriptions or tags, reports launch-template versions differently, and drops some defaults (`aws_autoscaling_policy.enabled`, predictive scaling). `scripts/test-with-moto.sh` therefore checks that the second plan adds and destroys nothing. Confirming a truly empty plan needs a run on real AWS (lesson 4); record the result in the next section.

## Mock apply: `MonitorInstances` returns HTTP 500 and the apply retries 25 times
The mock does not implement detailed monitoring for single instances. Detailed monitoring costs extra and is not needed for this lab, so it is not enabled on the bastion.

## Trivy findings
First pass: AWS-0054 (plain HTTP), AWS-0104 (open egress, three rules), AWS-0053 (internet-facing load balancer), AWS-0095 (unencrypted SNS topic), AWS-0017 (log group CMK). Fixed 0054 (optional HTTPS and redirect via `certificate_arn`) and 0095 (KMS key). The others are accepted with a `#trivy:ignore` comment containing the reason, next to the resource.

## SNS topic encryption and CloudWatch alarms
Encrypting the topic with the AWS-managed key `alias/aws/sns` silently stops alarm notifications (CloudWatch cannot use that key). The topic uses its own KMS key whose policy allows `cloudwatch.amazonaws.com`.

## Real-AWS notes
(To be filled in during the first real deployment: playground restrictions, time to healthy targets, anything that differed from the mock.)
