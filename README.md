# AWS VPC Terraform Lab: a Production-Style Web Setup

Describe a secure, self-repairing website setup on Amazon Web Services (AWS) as code with Terraform. You can test the whole thing on your own computer first, with no AWS account and no cost, then deploy it for real if you want to.

## Table of contents

1. [Overview](#1-overview)
2. [What you will learn](#2-what-you-will-learn)
3. [What you will build](#3-what-you-will-build)
4. [Prerequisites](#4-prerequisites)
5. [Quick start](#5-quick-start)
6. [The lessons](#6-the-lessons)
7. [How to know it works](#7-how-to-know-it-works)
8. [Project layout](#8-project-layout)
9. [Key terms in plain words](#9-key-terms-in-plain-words)
10. [Problems found while testing](#10-problems-found-while-testing)
11. [Limits of this project](#11-limits-of-this-project)
12. [Cleaning up](#12-cleaning-up)
13. [License](#13-license)

## 1. Overview

### The story
A company wants to put a web application on the internet. The rules are:

- Visitors can reach it from the internet, but the servers that run it are **never directly exposed**.
- If one data center building fails, the site **stays up**.
- If a server dies or gets busy, the system **replaces or adds servers by itself**.
- Staff can log in for maintenance only from **one trusted address**, and only through one guarded entry point.
- The whole setup can be **created and destroyed from code** in minutes, so it is repeatable.
- Someone is **alerted** when something goes wrong.

This project is that setup, written in Terraform, with the testing and safety checks a real team would put around infrastructure code.

### What is Terraform?
Terraform lets you write down what you want in text files ("I want a network, two servers and a load balancer") and then builds exactly that. Run it again and it only changes what is different. Run `terraform destroy` and it removes everything it built.

### An important honest note
This code has been **tested against a mock of AWS** (a pretend AWS running on your computer) and scanned for security problems. It has **not been run on a real AWS account yet**. Lesson 4 shows how to do that if you want to.

## 2. What you will learn

- How an AWS network is laid out: VPC, public and private subnets, internet gateway, NAT gateway, route tables
- How to spread a system over two Availability Zones (separate data center buildings)
- How a load balancer, an Auto Scaling group and health checks work together
- How security groups can be chained so each layer only talks to the layer next to it
- How to keep servers private and log in only through a bastion host
- How to write Terraform: variables, outputs, modules, and checks on the values people enter
- How to test infrastructure code without paying for it
- How to scan infrastructure code for security mistakes

## 3. What you will build

```mermaid
flowchart TB
    Internet((Internet))
    subgraph VPC["VPC 10.20.0.0/16  (2 Availability Zones)"]
      IGW[Internet gateway]
      subgraph Public["Public subnets"]
        ALB["Application Load Balancer<br/>HTTP 80 (HTTPS optional)"]
        Bastion["Bastion host<br/>SSH from the admin IP only"]
        NAT["NAT gateway"]
      end
      subgraph Private["Private subnets"]
        ASG["Auto Scaling group<br/>2 to 4 app servers<br/>Docker, no public address"]
      end
      Logs["VPC flow logs -> CloudWatch"]
      Alarms["CloudWatch alarms -> SNS (encrypted)"]
    end
    Internet --> IGW --> ALB
    Internet -- "SSH 22 (your IP only)" --> Bastion
    ALB -- "HTTP 80 (from the load balancer only)" --> ASG
    Bastion -- "SSH 22" --> ASG
    ASG -- "outbound only" --> NAT --> IGW
    ASG -. "keeps CPU near 50%" .-> ASG
```

| Piece | What it does |
|---|---|
| **VPC** | Your own private network inside AWS. |
| **Public subnets** | The part of the network that is reachable from the internet. Holds the load balancer, the bastion and the NAT gateway. |
| **Private subnets** | The hidden part. The app servers live here and have no public address. |
| **Load balancer** | The front door. Spreads visitors across the app servers and checks which are healthy. |
| **Auto Scaling group** | Keeps 2 to 4 app servers running, replaces broken ones and adds more when busy. |
| **Bastion host** | The one guarded machine staff use to reach the private servers. |
| **NAT gateway** | Lets the private servers reach out to the internet (for updates) without letting the internet reach in. |
| **Flow logs, alarms and alerts** | Record network activity, watch for unhealthy servers and errors, and send an encrypted notification. |

## 4. Prerequisites

### To test offline (free, no AWS account)
| Software | Why you need it |
|---|---|
| Docker | Runs the mock AWS and the security scanner |
| Terraform 1.6 or newer | Reads the code and builds the setup |
| Git | Downloads this project |

### To deploy for real (optional)
- An AWS account you control, and access keys kept in **environment variables only** (never stored in files in this project).
- An SSH public key.
- **Cost warning:** about 0.07 US dollars per hour while it runs (load balancer and NAT gateway), plus three small `t3.micro` servers. Always destroy it when you finish.

### What you should already know
Basic terminal use. The lessons explain AWS networking and Terraform from the beginning.

## 5. Quick start

### Test offline (free)

```bash
git clone https://github.com/Xanquisher/aws-vpc-terraform-lab.git
cd aws-vpc-terraform-lab

bash scripts/test-with-moto.sh
docker run --rm -v "$PWD":/src aquasec/trivy:latest config /src
```

The first command starts a mock AWS, builds everything on it, checks it and tears it down. The second scans the code for security problems.

### Deploy on real AWS (optional)

Follow [lessons/04-deploy-for-real.md](lessons/04-deploy-for-real.md). In short:

```bash
cp terraform.tfvars.example terraform.tfvars     # set admin_cidr (your IP /32) and ssh_public_key
terraform init
terraform plan -out=tfplan
terraform apply tfplan
curl http://$(terraform output -raw alb_dns_name)/    # after 3 to 5 minutes
terraform destroy                                      # always, when finished
```

### Two ways to use this project
| If you want to... | Do this |
|---|---|
| **Learn** | Follow the [lessons](lessons/) in order. |
| **See the result without any cost** | Run the offline test above. |

## 6. The lessons

| # | Lesson | What you do |
|---|---|---|
| 1 | AWS networking concepts | Learn VPCs, subnets, gateways and security groups |
| 2 | Terraform basics | Learn how the code is organised and how Terraform works |
| 3 | Test without AWS | Run the mock and the security scan |
| 4 | Deploy for real | Build it on a real account and tear it down again |
| 5 | Hardening and next steps | See what was secured and what comes next |

## 7. How to know it works

Everything below was run **without an AWS account**.

**The offline test (`scripts/test-with-moto.sh`): 11 passed, 0 failed.**
- The code is formatted correctly and valid.
- Terraform built everything on the mock AWS, creating 49 resources.
- The expected results exist: a load balancer address, a bastion public address, 2 public and 2 private subnets.
- Running the plan a second time adds and destroys nothing.
- `terraform destroy` removed everything and left the state empty.

**The security scan (Trivy): 0 findings** at medium, high or critical level.
- Fixed: optional HTTPS with redirect, and an encrypted alert topic.
- Accepted, each with a written reason next to the code: a public load balancer (it is meant to be public), outbound web access for installing packages, plain HTTP when no certificate is supplied, and default log-group encryption.

**What a mock cannot prove.** It cannot show that servers really start, that health checks pass, that the NAT path works, that scaling works, or that the second plan is completely empty. (On the mock, the second plan lists 7 harmless in-place differences, explained in `docs/troubleshooting.md`.) Lesson 4 is how to confirm these on real AWS.

## 8. Project layout

| Where | What is in it |
|---|---|
| `versions.tf`, `variables.tf`, `main.tf`, `outputs.tf` | The main Terraform files: settings, inputs, what to build and what to print |
| `terraform.tfvars.example` | A template for your own values |
| `modules/network/` | The network: VPC, subnets, gateways, route tables, flow logs |
| `modules/app/` | The application tier: load balancer, servers, scaling, bastion, alarms, security groups |
| `scripts/test-with-moto.sh` | The offline test |
| `lessons/` | Five lessons |
| `docs/troubleshooting.md` | The log of problems found and fixed |

## 9. Key terms in plain words

| Term | What it means |
|---|---|
| **AWS** | Amazon's cloud: rented computers and services you control from code or a website. |
| **Terraform** | A tool that builds infrastructure from text files. |
| **VPC** | A private network of your own inside AWS. |
| **Subnet** | A section of the network. Public ones face the internet, private ones do not. |
| **Availability Zone (AZ)** | A separate data center building in the same region. Using two protects you if one fails. |
| **Internet gateway** | The door between your VPC and the internet. |
| **NAT gateway** | A one-way door that lets private servers reach out but blocks the internet from reaching in. |
| **Security group** | A firewall around a server. Here they are chained, so each only accepts traffic from the layer before it. |
| **Load balancer** | Spreads visitors across several servers and skips unhealthy ones. |
| **Auto Scaling group** | Keeps the right number of servers running and replaces broken ones. |
| **Bastion host** | The one guarded machine used to log in to private servers. |
| **IMDSv2** | A safer way for a server to read its own details, which blocks a common attack. |
| **CloudWatch / SNS** | AWS services for alarms and for sending notifications. |
| **KMS** | AWS service for encryption keys. |
| **Mock (moto)** | A pretend AWS that runs on your computer, for testing. |
| **Trivy** | A scanner that finds security mistakes in code. |
| **Module** | A reusable bundle of Terraform code. |

## 10. Problems found while testing

These real problems came up while the project was built. More detail is in [docs/troubleshooting.md](docs/troubleshooting.md).

- **A mock is a cheap way to find real mistakes.** It found a managed policy the mock does not include, an invalid placeholder SSH key, and a scaling group that waits 10 minutes for health checks a mock can never pass.
- **The security scan found five issues on the first pass.** Some were fixed (optional HTTPS, an encrypted alert topic with its own key because CloudWatch cannot publish to a topic encrypted with the AWS-managed key). The rest were accepted with a written reason.
- **Input checks can be a security control.** The variable for the SSH source refuses `0.0.0.0/0`, which would open SSH to the whole internet.
- **Looking up the server image through a public AWS setting** avoids hard-coded image IDs that go out of date.

## 11. Limits of this project

- **Not yet applied on real AWS.** Everything is validated, scanned and applied against a mock only. Treat anything not confirmed in lesson 4 as untested.
- The app servers run a public demo container (`nginxdemos/hello`), not the shop from the Docker and Kubernetes project.
- One NAT gateway (to save cost), Terraform state kept locally, no web application firewall, no HTTPS unless you supply a certificate.
- No separate environments and no automatic pipeline for the Terraform code.
- All IP addresses and account numbers in examples are placeholders.

## 12. Cleaning up

| Goal | Command |
|---|---|
| Remove everything built on real AWS | `terraform destroy` |
| Remove the offline test containers | They are removed by the test script when it finishes. |

## 13. License

MIT. See [LICENSE](LICENSE).
