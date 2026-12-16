# Deployment screenshots

Highly available WordPress on AWS (Terraform), deployed and tested on 16 Dec 2026, then destroyed.
Account number, domain, usernames and ARNs are blacked out.

## 01-deployment
- 01 Target group: 2 healthy targets, one per Availability Zone (ap-southeast-1a and 1b).
- 02 Auto Scaling group: 2 InService instances in 2 Availability Zones.
- 03 RDS MySQL with Multi-AZ = Yes.
- 04 RDS database status Available.
- 05 VPC resource map: 6 subnets across 2 AZs, route tables, internet gateway, 2 NAT gateways.
- 06 `terraform apply` complete (launch template fix applied).
- 07 WordPress front page served through CloudFront and the load balancer.
- 08 WordPress admin dashboard.
- 09 `terraform destroy` complete: 74 resources destroyed.

## 02-asg-failover (web tier, active-active)
1. Before: site loads, two servers running.
2. Terminate one server.
3. Site still loads while the server is shutting down.
4. Server terminated.
5. Target group: 1 healthy, 1 initial (replacement registering).
6. Target group: 2 healthy again.
7. Replacement server running.
8. Auto Scaling activity log: termination, then replacement launched automatically.

## 03-rds-failover (database, active-passive Multi-AZ)
1. Reboot with failover selected.
2. Status Rebooting.
3. Status Available again, about 2 minutes later.
4. RDS Recent events: Multi-AZ failover started (20:39) and completed (20:40).

## Troubleshooting story
The first boot script failed with "php: command not found" because `php-cli` was not installed (only `php-fpm`).
Found via Session Manager and /var/log/cloud-init-output.log, fixed by adding `php-cli` to the install line in
`modules/compute/templates/user_data.sh.tpl`, then replacing the servers.
