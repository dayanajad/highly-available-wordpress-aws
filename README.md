# Highly available WordPress on AWS (Terraform)

A modular Terraform project that builds a production-style website for a **fictional regional freight and logistics company**: service pages, a news blog and a quote-request form.

**The scenario.** Traffic spikes around peak shipping seasons and marketing campaigns, and every hour of downtime means lost quote requests. So the site runs on autoscaling servers behind a load balancer, across two Availability Zones, with a Multi-AZ database.

> **Status:** validated with `terraform fmt`, `validate` and `plan` (74 resources). It has **not** been deployed. The domain and Route 53 zone in the example variables are placeholders.

## Architecture

![Architecture](docs/architecture.png)

Traffic flow: Visitor → Route 53 → CloudFront (HTTPS) → Application Load Balancer (HTTPS) → Auto Scaling group of EC2 instances (private subnets) → RDS MySQL (private database subnets).

![Module dependencies](docs/module-dependencies.png)

## Modules

| Module | What it creates |
|---|---|
| `network` | VPC, 2 public + 2 app + 2 database subnets, internet gateway, one NAT gateway and app route table per AZ |
| `security` | 3 security groups (ALB, app, database) and 3 network ACLs |
| `database` | Encrypted Multi-AZ RDS MySQL 8.4, DB subnet group, RDS-managed password in Secrets Manager |
| `iam` | EC2 role that can read only two secrets, plus Session Manager access, and the instance profile |
| `certificates` | Two ACM certificates with DNS validation (CloudFront's must live in us-east-1) |
| `compute` | ALB with HTTPS listener, launch template, Auto Scaling group (2 to 4), CPU alarms and scaling policies |
| `cdn` | CloudFront distribution and the Route 53 records |

The root module wires everything together. It also generates the shared secret header (CloudFront to ALB) and the WordPress keys and salts.

## Design decisions

- **Three tiers across two AZs.** Public subnets hold the ALB and NAT gateways, private app subnets hold the servers, and private database subnets have no internet route at all.
- **High availability over cost.** One NAT gateway per AZ and a Multi-AZ database mean losing an AZ does not take the site down. `db_multi_az` can be set to `false` for a cheaper test copy.
- **CloudFront in front, ALB locked down.** The ALB only accepts traffic from CloudFront's managed prefix list, and the listener returns 403 unless the request carries a secret header (`X-Origin-Verify`) that only CloudFront sends.
- **HTTPS on every public hop.** CloudFront to the ALB uses a second certificate for `origin.<domain>`. TLS ends at the ALB, and traffic to the instances is plain HTTP inside the private subnets, restricted by security groups and NACLs.
- **No passwords in code.** The database password is created and stored by RDS in Secrets Manager. The WordPress keys and salts are generated once by Terraform and stored in a second secret, so every server shares them and logins work on all servers. The instance role may read only those two secrets.
- **Hardened instances.** IMDSv2 is required (protects against SSRF credential theft), disks are encrypted, and access is through Session Manager, so there are no SSH keys and no port 22.
- **Scaling.** CloudWatch alarms add a server when CPU stays above 80% for 30 minutes (six 5-minute periods) and remove one when it stays below 40% for 30 minutes. Terraform ignores `desired_capacity` so a later `plan` does not undo what autoscaling did.

## Usage

Requires Terraform 1.5 or newer and AWS credentials.

```bash
cp terraform.tfvars.example terraform.tfvars   # then edit the values
terraform init
terraform fmt -check -recursive
terraform validate
terraform plan -out=tfplan
```

**`terraform apply` creates real, paid resources** (two NAT gateways, a Multi-AZ RDS instance, an ALB and CloudFront). It also needs a real domain and Route 53 hosted zone, because certificate validation depends on DNS. Remove everything with `terraform destroy`.

## Limitations and future improvements

| Improvement | Benefit | Trade-off |
|---|---|---|
| ALB in private subnets, reached by CloudFront through VPC origins | No public path to the ALB at all; the secret header becomes optional | Newer feature, more moving parts |
| End-to-end TLS (HTTPS from ALB to instances) | Encrypts the last hop too | Certificates on every instance |
| Shared storage for uploads (EFS, or S3 offload) | Uploads and plugins are visible on every server (needed now that two servers run) | Extra cost and a plugin or mount to manage |
| Complete the WordPress installer automatically (WP-CLI) | Closes the window where the first visitor could create the admin account | More boot-script logic |
| Pre-built image (Packer or EC2 Image Builder) | Faster, repeatable scale-out | An image pipeline to maintain |
| AWS WAF on CloudFront | Blocks common web attacks at the edge | Monthly cost and rule tuning |
| Remote Terraform state (S3 with locking) | Safe team use; encrypted storage for state, which holds generated secrets | Bootstrap bucket and permissions |
| Access logs, VPC flow logs, alarms on 5xx and RDS metrics | Visibility and alerting | Storage cost |
| Rotation of the secret header and the database secret | Limits damage if a secret leaks | Rotation automation |
| RDS deletion protection and a final snapshot | Protects against accidental data loss | `terraform destroy` needs extra steps |

## What I learned

I designed this project and made the decisions in it. It went through several rounds of changes, and each one meant weighing trade-offs: cost against availability, simplicity against security, and what to build now against what to list as a future improvement. Examples are the second certificate so CloudFront can reach the load balancer over HTTPS, the shared WordPress keys so logins work on every server, and keeping the secrets out of the code.

After finishing, I reviewed my own design and found problems I had missed: RDS rotates its managed password every seven days but the servers only read it at boot, the boot script traced secrets into the log, and the web tier started with a single server. I have fixed the logging and the server count. I am working through the rest: a dedicated application database user, a health check that does not depend on the database, and deletion protection.

I then deployed it in my AWS account, tested it, and destroyed it the same day. The first deploy exposed two bugs. The Auto Scaling group failed because its service-linked role had not propagated yet, and the servers never became healthy because the boot script was missing `php-cli`. I found that one in the cloud-init log through Session Manager and fixed it. I then terminated a web server and forced an RDS failover reboot, and the site stayed up both times. Screenshots are in `deploy-screenshots/`.

Next I want to make Terraform wait for healthy servers, then add a Docker and GitHub Actions pipeline to my projects.
