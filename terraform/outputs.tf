output "vault_addr" {
  value       = var.vault_addr
  description = "Vault server address"
}

output "jwt_auth_path" {
  value       = vault_jwt_auth_backend.github.path
  description = "JWT auth method path"
}

output "github_actions_role" {
  value       = vault_jwt_auth_backend_role.github_actions.role_name
  description = "GitHub Actions OIDC role name"
}

output "aws_secret_engine_path" {
  value       = vault_aws_secret_backend.aws.path
  description = "AWS secret engine path"
}

output "aws_creds_path" {
  value       = "aws/creds/${vault_aws_secret_backend_role.ci_cd.name}"
  description = "Path to request AWS credentials"
}

output "database_secret_engine_path" {
  value       = vault_database_secret_backend.postgres.path
  description = "Database secret engine path"
}

output "postgres_creds_path" {
  value       = "database/creds/${vault_database_secret_backend_role.postgres_role.name}"
  description = "Path to request PostgreSQL credentials"
}
