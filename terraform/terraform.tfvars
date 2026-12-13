region       = "ap-southeast-2"
project_name = "aws-network-lab"
vpc_cidr     = "10.0.0.0/16"

public_subnet_cidrs  = ["10.0.1.0/24", "10.0.2.0/24", "10.0.3.0/24"]
private_subnet_cidrs = ["10.0.11.0/24", "10.0.12.0/24", "10.0.13.0/24"]

# Leave empty to automatically select the first three available AZs.
availability_zones = []

enable_nat_gateway = true
single_nat_gateway = false # true = lower cost; false = per-AZ high availability
