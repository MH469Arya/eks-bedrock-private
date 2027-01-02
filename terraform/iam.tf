# Looks up your AWS account ID, so it isn't hard-coded
data "aws_caller_identity" "current" {}

# ---- WHO can use the role: only EKS Pod Identity, only in this account ----
data "aws_iam_policy_document" "app_trust" {
  statement {
    effect  = "Allow"
    actions = ["sts:AssumeRole", "sts:TagSession"]

    principals {
      type        = "Service"
      identifiers = ["pods.eks.amazonaws.com"]
    }

    condition {
      test     = "StringEquals"
      variable = "aws:SourceAccount"
      values   = [data.aws_caller_identity.current.account_id]
    }
  }
}

resource "aws_iam_role" "app" {
  name               = "eks-bedrock-bedrock-api"
  description        = "Lets the genai/bedrock-api pod invoke Bedrock"
  assume_role_policy = data.aws_iam_policy_document.app_trust.json
}

# ---- WHAT the role can do: invoke one model, nothing else ----
data "aws_iam_policy_document" "app_bedrock" {
  statement {
    sid     = "InvokeNovaMicro"
    effect  = "Allow"
    actions = ["bedrock:InvokeModel", "bedrock:InvokeModelWithResponseStream"]
    resources = [
      "arn:aws:bedrock:us-east-1::foundation-model/amazon.nova-micro-v1:0",
    ]
  }

  # Defence in depth: if these credentials are ever stolen, they are useless
  # outside the VPC, because Bedrock calls must arrive through our endpoint
  statement {
    sid       = "DenyBedrockOutsideVpcEndpoint"
    effect    = "Deny"
    actions   = ["bedrock:*"]
    resources = ["*"]

    condition {
      test     = "StringNotEquals"
      variable = "aws:SourceVpce"
      values   = [module.vpc_endpoints.endpoints["bedrock_runtime"].id]
    }
  }
}

resource "aws_iam_role_policy" "app_bedrock" {
  name   = "bedrock-invoke"
  role   = aws_iam_role.app.id
  policy = data.aws_iam_policy_document.app_bedrock.json
}

# ---- WHICH pod gets it: ServiceAccount "bedrock-api" in namespace "genai" ----
resource "aws_eks_pod_identity_association" "app" {
  cluster_name    = module.eks.cluster_name
  namespace       = "genai"
  service_account = "bedrock-api"
  role_arn        = aws_iam_role.app.arn
}