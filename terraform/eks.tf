module "eks" {
  source  = "terraform-aws-modules/eks/aws"
  version = "~> 21.0"

  name               = "eks-bedrock"
  kubernetes_version = "1.36"

  # API server: private access for nodes inside the VPC,
  # public access only from your IP (so kubectl works from your laptop)
  endpoint_private_access      = true
  endpoint_public_access       = true
  endpoint_public_access_cidrs = var.admin_cidrs

  # Whoever runs terraform apply becomes cluster admin
  enable_cluster_creator_admin_permissions = true

  # Pod Identity replaces IRSA, so no OIDC provider is needed
  enable_irsa = false

  vpc_id     = module.vpc.vpc_id
  subnet_ids = module.vpc.private_subnets

  # Core add-ons. before_compute = true installs networking and Pod Identity
  # before the nodes start, so nodes join with working pod networking.
  addons = {
    vpc-cni = {
      before_compute = true
      # Turn on the VPC CNI network policy agent so NetworkPolicy objects are enforced
      configuration_values = jsonencode({ enableNetworkPolicy = "true" })
    }
    eks-pod-identity-agent = {
      before_compute = true
    }
    kube-proxy = {}
    coredns    = {}
  }

  eks_managed_node_groups = {
    default = {
      ami_type       = "AL2023_x86_64_STANDARD"
      instance_types = ["t3.medium", "t3a.medium"] # two types: better Spot availability
      capacity_type  = "SPOT"                      # much cheaper than On-Demand

      min_size     = 1
      max_size     = 3
      desired_size = 2
    }
  }
}