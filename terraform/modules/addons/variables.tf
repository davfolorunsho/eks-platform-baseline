variable "cluster_name" {
  description = "EKS cluster name"
  type        = string
}

variable "environment" {
  description = "Deployment environment (e.g. prod, staging, dev)"
  type        = string
}

variable "oidc_provider_arn" {
  description = "ARN of the OIDC provider for IRSA"
  type        = string
}

variable "oidc_provider_url" {
  description = "URL of the OIDC provider"
  type        = string
}

variable "datadog_api_key" {
  description = "Datadog API key"
  type        = string
  sensitive   = true
}

variable "datadog_app_key" {
  description = "Datadog application key"
  type        = string
  sensitive   = true
}

variable "alb_controller_chart_version" {
  description = "Helm chart version for AWS Load Balancer Controller"
  type        = string
  default     = "1.8.1"
}

variable "external_dns_chart_version" {
  description = "Helm chart version for External-DNS"
  type        = string
  default     = "1.14.4"
}

variable "cert_manager_chart_version" {
  description = "Helm chart version for Cert-Manager"
  type        = string
  default     = "v1.15.1"
}

variable "datadog_chart_version" {
  description = "Helm chart version for Datadog Agent"
  type        = string
  default     = "3.68.0"
}

variable "reloader_chart_version" {
  description = "Helm chart version for Reloader"
  type        = string
  default     = "1.0.115"
}

variable "tags" {
  description = "Tags to apply to all resources"
  type        = map(string)
  default     = {}
}
