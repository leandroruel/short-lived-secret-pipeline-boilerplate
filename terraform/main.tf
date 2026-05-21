terraform {
  required_version = ">= 1.0"

  required_providers {
    vault = {
      source  = "hashicorp/vault"
      version = "~> 3.0"
    }
  }
}

provider "vault" {
  address = var.vault_addr
  token   = var.vault_token

  # Skip TLS verification (development only)
  skip_tls_verify = var.skip_tls_verify
}

# Enable JWT auth method for OIDC
resource "vault_jwt_auth_backend" "github" {
  path              = "jwt"
  type              = "jwt"
  oidc_discovery_url = "https://token.actions.githubusercontent.com"
  oidc_client_id    = "sts.${var.aws_account_id}.amazonaws.com"

  bound_issuer = "https://token.actions.githubusercontent.com"
}

# GitHub OIDC role
resource "vault_jwt_auth_backend_role" "github_actions" {
  backend   = vault_jwt_auth_backend.github.path
  role_name = "github-actions"

  bound_audiences = ["sts.${var.aws_account_id}.amazonaws.com"]
  bound_subject   = "repo:${var.github_org}/${var.github_repo}:*"

  user_claim = "actor"
  role_type  = "jwt"
  policies   = ["ci-cd-policy"]
}

# Vault policy for CI/CD
resource "vault_policy" "ci_cd" {
  name = "ci-cd-policy"

  policy = <<EOT
# Read own token metadata
path "auth/token/lookup-self" {
  capabilities = ["read"]
}

# AWS Dynamic Secrets
path "aws/creds/ci-cd-role" {
  capabilities = ["read"]
}

# Database Dynamic Secrets
path "database/creds/ci-cd-role" {
  capabilities = ["read"]
}

# Kubernetes auth
path "kubernetes/creds/ci-cd-role" {
  capabilities = ["read"]
}

# Generic KV secrets
path "secret/data/ci-cd/*" {
  capabilities = ["read"]
}

# List capabilities for audit
path "secret/metadata/ci-cd/*" {
  capabilities = ["list"]
}
EOT
}

# AWS Secret Engine for dynamic credentials
resource "vault_aws_secret_backend" "aws" {
  access_key = var.aws_access_key
  secret_key = var.aws_secret_key
}

# AWS role for CI/CD (dynamic credentials)
resource "vault_aws_secret_backend_role" "ci_cd" {
  backend         = vault_aws_secret_backend.aws.path
  name            = "ci-cd-role"
  credential_type = "iam_user"

  policy_document = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Action = [
          "ecr:GetAuthorizationToken",
          "ecr:BatchGetImage",
          "ecr:GetDownloadUrlForLayer",
          "ecr:PutImage",
          "ecr:InitiateLayerUpload",
          "ecr:UploadLayerPart",
          "ecr:CompleteLayerUpload"
        ]
        Resource = "*"
      },
      {
        Effect = "Allow"
        Action = [
          "s3:GetObject",
          "s3:PutObject"
        ]
        Resource = "arn:aws:s3:::ci-cd-*/*"
      }
    ]
  })
}

# PostgreSQL Dynamic Secrets
resource "vault_database_secret_backend_connection" "postgres" {
  backend       = vault_database_secret_backend.postgres.path
  name          = "postgres"
  plugin_name   = "postgresql-database-plugin"
  allowed_roles = ["ci-cd-role"]

  data = {
    connection_url = var.postgres_connection_url
    username       = var.postgres_admin_user
    password       = var.postgres_admin_password
  }
}

resource "vault_database_secret_backend" "postgres" {
  path = "database"
}

resource "vault_database_secret_backend_role" "postgres_role" {
  backend       = vault_database_secret_backend.postgres.path
  name          = "ci-cd-role"
  db_name       = vault_database_secret_backend_connection.postgres.name
  creation_statements = [
    "CREATE ROLE \"{{name}}\" WITH LOGIN PASSWORD '{{password}}' VALID UNTIL '{{expiration}}' IN ROLE ci_cd_role;"
  ]
  default_ttl = 1800  # 30 minutes
  max_ttl     = 3600  # 1 hour
}

# Generic KV Secret for API tokens
resource "vault_generic_secret" "api_tokens" {
  path      = "secret/ci-cd/api-tokens"
  data_json = jsonencode({
    docker_hub = var.docker_hub_token
    github_pat = var.github_pat
  })
}

# Enable Key/Value secrets engine
resource "vault_mount" "secrets" {
  path        = "secret"
  type        = "kv"
  options     = { version = "2" }
  description = "KV v2 Secrets Engine for CI/CD"
}

# Audit logging
resource "vault_audit" "file" {
  type = "file"

  options = {
    file_path = "/vault/logs/audit.log"
  }
}
