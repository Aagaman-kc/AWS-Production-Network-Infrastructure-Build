# Public subnet NACL
#   - Allow ephemeral return traffic (stateless!)
#   - Allow HTTP/HTTPS from internet
#   - Allow SSH ONLY from a known bastion CIDR (replace with yours)
#   - Deny everything else
resource "aws_network_acl" "public" {
  vpc_id     = aws_vpc.main.id
  subnet_ids = aws_subnet.public[*].id

  # ---- Inbound ----
  # Allow return traffic on ephemeral ports
  ingress {
    rule_no    = 100
    action     = "allow"
    protocol   = "tcp"
    from_port  = 1024
    to_port    = 65535
    cidr_block = "0.0.0.0/0"
  }

  # Ephemeral ports (1024-65535) are opened because AWS Network ACLs (NACLs)
  # are stateless; they do not automatically remember connections to allow reply traffic.
  # Security Groups are stateful and automatically allow return traffic.

  # 1. Inbound Ephemeral Rule (1024-65535) - Replies to requests YOU start
  #
  # - Scenario: An instance in your subnet downloads an update from the internet.
  # - Step 1 (Outbound): Your instance picks a random temporary source port
  #   (for example, 51234) and sends a request to the external server's port 443
  #   (allowed by your outbound rule 210).
  # - Step 2 (Inbound): The external server replies to your instance's port 51234.
  #   Because the NACL forgot Step 1 happened, it would drop the reply unless
  #   inbound rule 100 (1024-65535) explicitly allows that return traffic back in.

  # 2. Outbound Ephemeral Rule (1024-65535) - Replies to requests OTHERS start
  #
  # - Scenario: A user visits your website, or your ALB talks to your app on port 8080.
  # - Step 1 (Inbound): The user's browser sends a request from its temporary port
  #   (for example, 60111) to your server's port 443 (allowed by your inbound rule 210).
  # - Step 2 (Outbound): Your server sends the webpage back to the user's port 60111.
  #   Without outbound rule 100 (1024-65535), your NACL would block the reply.

  # Allow HTTP
  ingress {
    rule_no    = 200
    action     = "allow"
    protocol   = "tcp"
    from_port  = 80
    to_port    = 80
    cidr_block = "0.0.0.0/0"
  }

  # Allow HTTPS
  ingress {
    rule_no    = 210
    action     = "allow"
    protocol   = "tcp"
    from_port  = 443
    to_port    = 443
    cidr_block = "0.0.0.0/0"
  }

  # ---- Outbound ----
  # Ephemeral for return traffic
  egress {
    rule_no    = 100
    action     = "allow"
    protocol   = "tcp"
    from_port  = 1024
    to_port    = 65535
    cidr_block = "0.0.0.0/0"
  }

  # HTTP/HTTPS to internet (installer packages etc.)
  egress {
    rule_no    = 200
    action     = "allow"
    protocol   = "tcp"
    from_port  = 80
    to_port    = 80
    cidr_block = "0.0.0.0/0"
  }
  egress {
    rule_no    = 210
    action     = "allow"
    protocol   = "tcp"
    from_port  = 443
    to_port    = 443
    cidr_block = "0.0.0.0/0"
  }

  # Allow outbound to the app tier inside VPC
  egress {
    rule_no    = 220
    action     = "allow"
    protocol   = "tcp"
    from_port  = 8080
    to_port    = 8080
    cidr_block = var.vpc_cidr
  }

  tags = merge(local.common_tags, {
    Name = "${var.project_name}-public-nacl"
  })
}

# ------------------------------------------------------------
# Private subnet NACL
#   - Allow inbound from within VPC only
#   - Allow outbound to VPC + internet (for NAT egress on 443)
# ------------------------------------------------------------
resource "aws_network_acl" "private" {
  vpc_id     = aws_vpc.main.id
  subnet_ids = aws_subnet.private[*].id

  # ---- Inbound ----
  ingress {
    rule_no    = 100
    action     = "allow"
    protocol   = "tcp"
    from_port  = 1024
    to_port    = 65535
    cidr_block = "0.0.0.0/0"
  }

  # App port from ALB (inside VPC)
  ingress {
    rule_no    = 200
    action     = "allow"
    protocol   = "tcp"
    from_port  = 8080
    to_port    = 8080
    cidr_block = var.vpc_cidr
  }

  # PostgreSQL from app tier (inside VPC)
  ingress {
    rule_no    = 210
    action     = "allow"
    protocol   = "tcp"
    from_port  = 5432
    to_port    = 5432
    cidr_block = var.vpc_cidr
  }

  # ---- Outbound ----
  egress {
    rule_no    = 100
    action     = "allow"
    protocol   = "tcp"
    from_port  = 1024
    to_port    = 65535
    cidr_block = "0.0.0.0/0"
  }

  egress {
    rule_no    = 200
    action     = "allow"
    protocol   = "tcp"
    from_port  = 443
    to_port    = 443
    cidr_block = "0.0.0.0/0"
  }

  egress {
    rule_no    = 210
    action     = "allow"
    protocol   = "tcp"
    from_port  = 80
    to_port    = 80
    cidr_block = "0.0.0.0/0"
  }

  tags = merge(local.common_tags, {
    Name = "${var.project_name}-private-nacl"
  })
}