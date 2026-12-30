module "vpc" {
  source  = "terraform-aws-modules/vpc/aws"
  version = "~> 6.0"

  name = "eks-bedrock"
  cidr = "10.20.0.0/16" # 65,536 IPs for the whole VPC

  azs = ["us-east-1a", "us-east-1b"] # EKS requires at least 2 AZs

  # One /20 (4,096 IPs) per AZ. EKS gives every pod its own VPC IP, so subnets need room.
  # 10.20.0.0/20  = 10.20.0.0  - 10.20.15.255
  # 10.20.16.0/20 = 10.20.16.0 - 10.20.31.255
  private_subnets = ["10.20.0.0/20", "10.20.16.0/20"]

  # Private-only: no NAT gateway, and no public subnets (so no internet gateway is created)
  enable_nat_gateway = false

  # Required so private VPC endpoints (Phase 2) can answer AWS DNS names with private IPs
  enable_dns_hostnames = true
  enable_dns_support   = true

  tags = {
    Project   = "eks-bedrock-private"
    ManagedBy = "terraform"
  }
}