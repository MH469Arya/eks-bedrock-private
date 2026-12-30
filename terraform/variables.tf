variable "admin_cidrs" {
  description = "IP ranges allowed to reach the EKS API endpoint. Use your own IP with /32."
  type        = list(string)

  validation {
    condition     = !contains(var.admin_cidrs, "0.0.0.0/0")
    error_message = "Don't open the Kubernetes API to the whole internet. Use your IP/32."
  }
}