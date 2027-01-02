# terraform/endpoints.tf
# Private entry points to AWS services. Traffic to these services stays on
# AWS's network, so the VPC needs no internet or NAT gateway.

# Only the app's IAM role may use the Bedrock endpoint, and only to invoke models
data "aws_iam_policy_document" "bedrock_endpoint" {
  statement {
    sid       = "AllowInvokeFromAppRoleOnly"
    effect    = "Allow"
    actions   = ["bedrock:InvokeModel", "bedrock:InvokeModelWithResponseStream"]
    resources = ["*"]

    principals {
      type        = "AWS"
      identifiers = ["*"]
    }

    condition {
      test     = "ArnEquals"
      variable = "aws:PrincipalArn"
      values   = [aws_iam_role.app.arn]
    }
  }
}

module "vpc_endpoints" {
  source  = "terraform-aws-modules/vpc/aws//modules/vpc-endpoints"
  version = "~> 6.0"

  vpc_id = module.vpc.vpc_id

  # One security group shared by all interface endpoints:
  # allow HTTPS (443) in from anything inside our VPC.
  create_security_group      = true
  security_group_name_prefix = "eks-bedrock-vpce-"
  security_group_description = "HTTPS from inside the VPC to AWS service endpoints"
  security_group_rules = {
    ingress_https = {
      description = "HTTPS from VPC"
      cidr_blocks = [module.vpc.vpc_cidr_block]
    }
  }

  endpoints = {
    # GATEWAY endpoint (free): adds a route to S3 in our route tables.
    # ECR stores image layers in S3, so nodes download them through here.
    s3 = {
      service         = "s3"
      service_type    = "Gateway"
      route_table_ids = module.vpc.private_route_table_ids
      tags            = { Name = "eks-bedrock-s3" }
    }

    # INTERFACE endpoints (paid): a private IP in each subnet.
    # private_dns_enabled = true makes the normal AWS hostname
    # (e.g. ecr.us-east-1.amazonaws.com) resolve to that private IP.

    ecr_api = { # image manifests and login tokens
      service             = "ecr.api"
      subnet_ids          = module.vpc.private_subnets
      private_dns_enabled = true
      tags                = { Name = "eks-bedrock-ecr-api" }
    }

    ecr_dkr = { # Docker registry: the actual pull
      service             = "ecr.dkr"
      subnet_ids          = module.vpc.private_subnets
      private_dns_enabled = true
      tags                = { Name = "eks-bedrock-ecr-dkr" }
    }

    ec2 = { # VPC CNI attaches network interfaces and IPs for pods
      service             = "ec2"
      subnet_ids          = module.vpc.private_subnets
      private_dns_enabled = true
      tags                = { Name = "eks-bedrock-ec2" }
    }

    sts = { # temporary credentials
      service             = "sts"
      subnet_ids          = module.vpc.private_subnets
      private_dns_enabled = true
      tags                = { Name = "eks-bedrock-sts" }
    }

    eks_auth = { # EKS Pod Identity hands IAM credentials to pods
      service             = "eks-auth"
      subnet_ids          = module.vpc.private_subnets
      private_dns_enabled = true
      tags                = { Name = "eks-bedrock-eks-auth" }
    }

    bedrock_runtime = { # the app calls the model through here
      service             = "bedrock-runtime"
      subnet_ids          = module.vpc.private_subnets
      private_dns_enabled = true
      policy              = data.aws_iam_policy_document.bedrock_endpoint.json
      tags                = { Name = "eks-bedrock-bedrock-runtime" }
    }
  }
}