variable "vault_addr" {
  description = "Vault server address"
  type        = string
  default     = "http://vault:8200"
}

variable "vault_token" {
  description = "Vault root token or auth token"
  type        = string
  sensitive   = true
}

variable "skip_tls_verify" {
  description = "Skip TLS verification (dev only)"
  type        = bool
  default     = true
}

variable "aws_account_id" {
  description = "AWS Account ID"
  type        = string
}

variable "aws_access_key" {
  description = "AWS Access Key for Vault to generate credentials"
  type        = string
  sensitive   = true
}

variable "aws_secret_key" {
  description = "AWS Secret Key for Vault to generate credentials"
  type        = string
  sensitive   = true
}

variable "github_org" {
  description = "GitHub organization"
  type        = string
}

variable "github_repo" {
  description = "GitHub repository name"
  type        = string
}

variable "postgres_connection_url" {
  description = "PostgreSQL connection URL"
  type        = string
  sensitive   = true
}

variable "postgres_admin_user" {
  description = "PostgreSQL admin username"
  type        = string
}

variable "postgres_admin_password" {
  description = "PostgreSQL admin password"
  type        = string
  sensitive   = true
}

variable "docker_hub_token" {
  description = "Docker Hub token"
  type        = string
  sensitive   = true
}

variable "github_pat" {
  description = "GitHub Personal Access Token"
  type        = string
  sensitive   = true
}
