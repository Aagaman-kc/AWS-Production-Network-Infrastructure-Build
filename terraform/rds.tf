# ------------------------------------------------------------
# RDS — private, three-AZ subnet group, encrypted
# ------------------------------------------------------------
resource "aws_db_subnet_group" "main" {
  name       = "${var.project_name}-db-subnet-group"
  subnet_ids = aws_subnet.private[*].id

  tags = merge(local.common_tags, {
    Name = "${var.project_name}-db-subnet-group"
  })
}

resource "aws_db_instance" "main" {
  identifier        = "${var.project_name}-db"
  engine            = "postgres"
  engine_version    = "16.4"
  instance_class    = "db.t3.micro"
  allocated_storage = 20
  storage_type      = "gp3"
  storage_encrypted = true

  db_name  = "appdb"
  username = "appadmin"
  password = random_password.db.result

  db_subnet_group_name   = aws_db_subnet_group.main.name
  vpc_security_group_ids = [aws_security_group.db.id]
  publicly_accessible    = false # <-- critical: no internet exposure
  multi_az               = false # t3.micro doesn't support Multi-AZ

  backup_retention_period = 1
  skip_final_snapshot     = true  # <-- lab only; false in prod
  deletion_protection     = false # <-- lab only; true in prod

  tags = merge(local.common_tags, {
    Name = "${var.project_name}-db"
    Tier = "db"
  })
}

# Password generation — never hard-code credentials
resource "random_password" "db" {
  length  = 24
  special = true
}

# Store in SSM Parameter Store so the app can read it (and so can you)
resource "aws_ssm_parameter" "db_password" {
  name  = "/app/db/password"
  type  = "SecureString"
  value = random_password.db.result

  tags = local.common_tags
}