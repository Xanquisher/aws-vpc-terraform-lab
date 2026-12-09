# Lesson 1: AWS networking in plain terms

## Scenario
A company wants a web application on AWS that anyone on the internet can reach, but whose servers are not directly exposed. You will design the network first, on paper, before writing any code. The design is the same one you will build with Terraform.

## Concept
- **Region and Availability Zone (AZ):** a region (us-east-1) contains several AZs, which are separate data centers. Spreading across two AZs means losing one data center does not take the application down.
- **VPC:** your private network inside AWS. Here `10.20.0.0/16`.
- **Subnet:** a slice of the VPC in one AZ.
  - **Public subnet:** has a route to the **internet gateway (IGW)**. The load balancer, the bastion host and the NAT gateway live here.
  - **Private subnet:** no inbound route from the internet. Application servers live here.
- **Route table:** decides where traffic goes. Public: `0.0.0.0/0 -> IGW`. Private: `0.0.0.0/0 -> NAT gateway` (outbound only).
- **NAT gateway:** lets private servers start connections to the internet (for updates) without letting the internet start connections to them.
- **Security group (SG):** a stateful firewall per resource. You allow what is needed; everything else is denied. SGs can reference other SGs: "the app servers accept HTTP only from the load balancer".
- **Network ACL:** a stateless firewall per subnet (this project keeps the defaults).
- **Bastion host:** one hardened entry point for administrators; the only machine with SSH exposed, and only to your IP.
- **Load balancer (ALB):** one public address that spreads requests across the app servers and removes unhealthy ones.
- **Auto Scaling group (ASG):** keeps N servers running, replaces broken ones, adds more under load.

```
Internet
   |
[IGW] ---------------------------- public subnets (2 AZs) ----------------------
   |        [ALB]            [bastion]            [NAT gateway]
   |           |                  |                     ^
   |   HTTP 80 | SSH 22 (admin IP only)                 | outbound only
   |           v                  v                     |
   +------------------------- private subnets (2 AZs) ---------------------
                 [app server]    [app server]   (Auto Scaling group)
```

## Do it (on paper)
1. Work out the CIDR plan: the VPC is a /16; each subnet is a /24. List the four subnet ranges for 2 AZs. (Check: `modules/network/main.tf`, `cidrsubnet()`.)
2. For each arrow in the diagram write which security group rule allows it.
3. Answer: what happens to the application if AZ-a disappears? To outbound internet access if the NAT gateway is in AZ-a? (This lab uses one NAT to save money; production uses one per AZ.)

## Check yourself
1. What makes a subnet "public"?
2. Why can private servers still download updates?
3. Why reference the load balancer's security group in the app's rule instead of an IP range?
4. Why does the bastion accept SSH only from your own IP?
5. What does the Auto Scaling group do that a fixed pair of servers does not?

## Your turn
Add a third, "data" tier on paper: a private subnet pair for a database that accepts connections only from the app servers. Which security group rule and which route table would it need? (No internet route at all.)
