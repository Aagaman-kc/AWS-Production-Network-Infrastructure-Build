# AWS Production Network Infrastructure Build

![VPC](docs/image/vpc.png)

This project builds a production-style AWS network in `ap-southeast-2` using Terraform. It covers VPC isolation, public and private subnets across multiple Availability Zones, Internet and NAT routing, Security Groups, Network ACLs, an internet-facing Application Load Balancer, and private RDS PostgreSQL.

## Project summary

| Item | Value |
|---|---|
| Cloud | Amazon Web Services |
| Region | `ap-southeast-2` |
| Infrastructure tool | Terraform |
| VPC CIDR | `10.0.0.0/16` |
| Public subnets | `10.0.1.0/24`, `10.0.2.0/24`, `10.0.3.0/24` |
| Private subnets | `10.0.11.0/24`, `10.0.12.0/24`, `10.0.13.0/24` |
| Application tier | Private subnets, port `8080` |
| Database tier | RDS PostgreSQL, private subnets, port `5432` |
| Public entry point | Internet-facing Application Load Balancer |

## Architecture

```text
                         Internet
                            |
                            v
        +---------------------------------------+
        | Application Load Balancer (public)    |
        | HTTP 80 / HTTPS 443                  |
        +-------------------+-------------------+
                            |
                            v 8080
        +---------------------------------------+
        | Application Security Group            |
        | Private subnets                      |
        +-------------------+-------------------+
                            |
                            v 5432
        +---------------------------------------+
        | RDS PostgreSQL Security Group         |
        | Private subnets, no public IP         |
        +---------------------------------------+
```

## Repository structure

```bash
terraform/
  alb.tf
  main.tf
  nacls.tf
  outputs.tf
  rds.tf
  security_groups.tf
  variables.tf
  vpc.tf

docs/
  notes/n1.md
  notes/n2.md
  image/
    vpc.png
    subnets.png
    route_table.png
    security_groups.png
    rds_sg.png
    Network_ACLs.png
```

## Documentation and findings

The complete theory, implementation, ALB explanation, RDS explanation, findings, deployment commands, and troubleshooting guide are in [Day 3 documentation](docs/notes/n2.md).

## Network evidence

### VPC

The VPC provides DNS support and hostname support inside the isolated `10.0.0.0/16` address space.

![VPC configuration](docs/image/vpc.png)

### Subnets

Public subnets contain the internet-facing ALB and Internet Gateway path. Private subnets contain application and RDS resources.

![Subnet configuration](docs/image/subnets.png)

### Route tables

Public route tables send internet traffic through the Internet Gateway. Private route tables send outbound traffic through NAT Gateways.

![Route table configuration](docs/image/route_table.png)

### Security Groups

The Security Groups enforce stateful, tier-to-tier traffic:

- ALB accepts HTTP/HTTPS from the internet.
- Application accepts port `8080` from the ALB SG.
- RDS accepts port `5432` from the application SG.

![Security Group configuration](docs/image/security_groups.png)

### RDS Security Group

The RDS SG is attached to private RDS instances and permits PostgreSQL only from the application SG.

![RDS Security Group](docs/image/rds_sg.png)

### Network ACLs

Network ACLs add stateless subnet-level filtering. The configuration includes ephemeral ports `1024-65535` so return traffic is not blocked.

![Network ACL configuration](docs/image/Network_ACLs.png)

## ALB implementation

The ALB uses public subnets and the ALB Security Group:

```bash
resource "aws_lb" "main" {
  name               = "${var.project_name}-alb"
  internal           = false
  load_balancer_type = "application"
  security_groups    = [aws_security_group.alb.id]
  subnets            = aws_subnet.public[*].id
}
```

- `internal = false` makes the ALB internet-facing.
- Public subnets provide the network entry point.
- The ALB SG allows public HTTP/HTTPS.
- Port `8080` forwards traffic to the application target group.
- Production should terminate HTTPS with an ACM certificate and redirect HTTP to HTTPS.

## RDS implementation

RDS PostgreSQL uses a private DB subnet group and database Security Group:

```bash
resource "aws_db_subnet_group" "main" {
  name       = "${var.project_name}-db-subnet-group"
  subnet_ids = aws_subnet.private[*].id
}

resource "aws_db_instance" "main" {
  identifier        = "${var.project_name}-db"
  engine            = "postgres"
  engine_version    = "16.4"
  instance_class    = "db.t3.micro"
  allocated_storage = 20
  storage_type      = "gp3"
  storage_encrypted = true

  db_subnet_group_name   = aws_db_subnet_group.main.name
  vpc_security_group_ids = [aws_security_group.db.id]
  publicly_accessible    = false
  multi_az               = false

  backup_retention_period = 1
  skip_final_snapshot     = true
  deletion_protection     = false
}
```

- RDS is placed only in private subnets.
- `publicly_accessible = false` prevents a public database endpoint.
- The DB SG accepts PostgreSQL only from the application SG.
- Storage is encrypted.
- The password is generated and stored in SSM SecureString.
- Production should enable Multi-AZ, longer backup retention, final snapshots, and deletion protection.

## Deploy

```bash
cd terraform
terraform init
terraform validate
terraform fmt -check
terraform plan -out=tfplan
terraform apply tfplan
```

## Verify

```bash
terraform output

terraform output -raw alb_dns_name
terraform output -raw db_endpoint

aws ec2 describe-security-groups \
  --filters "Name=tag:Project,Values=aws-network-lab" \
  --output table \
  --no-cli-pager

aws rds describe-db-instances \
  --query "DBInstances[*].[DBInstanceIdentifier,DBInstanceStatus,PubliclyAccessible,Endpoint.Address]" \
  --output table \
  --no-cli-pager
```

Test the public ALB endpoint:

```bash
curl -I "http://$(terraform output -raw alb_dns_name)"
```

## Destroy

```bash
cd terraform
terraform destroy
```

## Key findings

- A public ALB should sit in public subnets while application resources remain private.
- Security Groups are the primary tier-to-tier firewall.
- Security Group references are safer than broad VPC CIDRs.
- RDS should use private subnets and `publicly_accessible = false`.
- Network ACLs are stateless and require explicit ephemeral return-port rules.
- A working configuration must be proven by health checks, Terraform validation, AWS CLI checks, and Reachability Analyzer.
