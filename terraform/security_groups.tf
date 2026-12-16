# alb securoty group that is internet facing
resource "aws_security_group" "alb" {
  name        = "${var.project_name}-alb-sg"
  description = "alb securoty group accepts https from internet and send to app tier"
  vpc_id      = aws_vpc.main.id
  ingress {
    description = "https from internet"
    from_port   = 443
    to_port     = 443
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }
  ingress {
    description = "http form internet"
    from_port   = 80
    to_port     = 80
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }
  tags = merge(local.common_tags, {
    Name = "${var.project_name}-alb-sg"
    Tier = "alb"
  })
}

# app security group- only accept trafic from the alb sg
resource "aws_security_group" "app" {
  name        = "${var.project_name}-app-sg"
  description = "App SG  accepts traffic from ALB SG only"
  vpc_id      = aws_vpc.main.id

  # App reaches the internet only via NAT (already provisioned)
  egress {
    description = "HTTPS outbound via NAT"
    from_port   = 443
    to_port     = 443
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = merge(local.common_tags, {
    Name = "${var.project_name}-app-sg"
    Tier = "app"
  })
}

#db-sg - only accept postgresql from app sg
# no internet outbound
resource "aws_security_group" "db" {
  name        = "${var.project_name}-db-sg"
  description = "DB SG accepts PostgreSQL from App SG only"
  vpc_id      = aws_vpc.main.id

  # Minimal egress — RDS needs outbound for backups/KMS/updates.
  # For a lab, allow HTTPS to the internet (via NAT from a private subnet).
  egress {
    description = "HTTPS outbound (KMS, S3 backups, update checks)"
    from_port   = 443
    to_port     = 443
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = merge(local.common_tags, {
    Name = "${var.project_name}-db-sg"
    Tier = "db"
  })
}

# 2. Add rules separately after both IDs exist
resource "aws_vpc_security_group_egress_rule" "alb_to_app" {
  security_group_id            = aws_security_group.alb.id
  referenced_security_group_id = aws_security_group.app.id
  from_port                    = 8080
  to_port                      = 8080
  ip_protocol                  = "tcp"
}

resource "aws_vpc_security_group_ingress_rule" "app_from_alb" {
  security_group_id            = aws_security_group.app.id
  referenced_security_group_id = aws_security_group.alb.id
  from_port                    = 8080
  to_port                      = 8080
  ip_protocol                  = "tcp"
}

resource "aws_vpc_security_group_egress_rule" "app_to_db" {
  security_group_id            = aws_security_group.app.id
  referenced_security_group_id = aws_security_group.db.id
  from_port                    = 5432
  to_port                      = 5432
  ip_protocol                  = "tcp"
}

resource "aws_vpc_security_group_ingress_rule" "db_from_app" {
  security_group_id            = aws_security_group.db.id
  referenced_security_group_id = aws_security_group.app.id
  from_port                    = 5432
  to_port                      = 5432
  ip_protocol                  = "tcp"
}