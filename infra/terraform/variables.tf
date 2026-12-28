variable "subscription_id" {
  description = "Azure subscription ID. Set it with TF_VAR_subscription_id so it is not saved in the repository."
  type        = string
}

variable "image" {
  description = "Task board image, used only if Terraform creates the app. After that the pipeline updates it."
  type        = string
  default     = "ghcr.io/dinu-gunawardhana/azure-taskboard:9d3ca0e108a8418ae269b7317f229e4f269742ee"
}
