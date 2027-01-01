resource "aws_ecr_repository" "app" {
  name                 = "eks-bedrock/bedrock-api"
  image_tag_mutability = "IMMUTABLE" # a tag can never be overwritten, so v1 always means the same image
  force_delete         = true        # lets terraform destroy delete the repo even with images inside

  image_scanning_configuration {
    scan_on_push = true # ECR scans every pushed image for known vulnerabilities
  }
}

# Keep only the 10 newest images, so old ones don't pile up storage costs
resource "aws_ecr_lifecycle_policy" "app" {
  repository = aws_ecr_repository.app.name

  policy = jsonencode({
    rules = [{
      rulePriority = 1
      description  = "Keep only the 10 most recent images"
      selection = {
        tagStatus   = "any"
        countType   = "imageCountMoreThan"
        countNumber = 10
      }
      action = { type = "expire" }
    }]
  })
}