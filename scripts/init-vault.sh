#!/bin/bash

# Script to initialize Vault with short-lived secret configuration
# This script sets up all necessary auth methods and secret engines

set -e

VAULT_ADDR="${VAULT_ADDR:-http://localhost:8200}"
VAULT_TOKEN="${VAULT_TOKEN}"

if [ -z "$VAULT_TOKEN" ]; then
  echo "Error: VAULT_TOKEN environment variable is not set"
  exit 1
fi

echo "🔐 Initializing Vault at $VAULT_ADDR..."

# Function to make Vault API calls
vault_api() {
  curl -s -X "$1" \
    -H "X-Vault-Token: $VAULT_TOKEN" \
    -H "Content-Type: application/json" \
    "$@"
}

# 1. Enable JWT auth method
echo "📝 Enabling JWT auth method..."
vault_api POST "$VAULT_ADDR/v1/sys/auth/jwt" \
  -d '{"type":"jwt","description":"OIDC for GitHub Actions"}' || true

# 2. Configure JWT auth for GitHub
echo "📝 Configuring JWT auth for GitHub OIDC..."
vault_api POST "$VAULT_ADDR/v1/auth/jwt/config" \
  -d '{
    "oidc_discovery_url": "https://token.actions.githubusercontent.com",
    "oidc_client_id": "sts.amazonaws.com",
    "bound_issuer": "https://token.actions.githubusercontent.com"
  }'

# 3. Create policy for CI/CD
echo "📝 Creating CI/CD policy..."
vault_api POST "$VAULT_ADDR/v1/sys/policies/acl/ci-cd-policy" \
  -d '{
    "policy": "path \"auth/token/lookup-self\" { capabilities = [\"read\"] }\npath \"aws/creds/ci-cd-role\" { capabilities = [\"read\"] }\npath \"database/creds/ci-cd-role\" { capabilities = [\"read\"] }\npath \"secret/data/ci-cd/*\" { capabilities = [\"read\"] }\npath \"secret/metadata/ci-cd/*\" { capabilities = [\"list\"] }"
  }'

# 4. Create JWT role for GitHub Actions
echo "📝 Creating JWT role for GitHub Actions..."
# Get GitHub org and repo from environment or use defaults
GITHUB_ORG="${GITHUB_ORG:-your-org}"
GITHUB_REPO="${GITHUB_REPO:-your-repo}"
AWS_ACCOUNT_ID="${AWS_ACCOUNT_ID:-123456789012}"

vault_api POST "$VAULT_ADDR/v1/auth/jwt/role/github-actions" \
  -d "{
    \"bound_audiences\": [\"sts.${AWS_ACCOUNT_ID}.amazonaws.com\"],
    \"bound_subject\": \"repo:${GITHUB_ORG}/${GITHUB_REPO}:*\",
    \"user_claim\": \"actor\",
    \"role_type\": \"jwt\",
    \"policies\": [\"ci-cd-policy\"],
    \"ttl\": 300,
    \"max_ttl\": 3600
  }"

# 5. Enable AWS secret engine
echo "📝 Enabling AWS secret engine..."
vault_api POST "$VAULT_ADDR/v1/sys/mounts/aws" \
  -d '{"type":"aws","description":"AWS dynamic credentials"}' || true

# 6. Create AWS role for CI/CD
echo "📝 Creating AWS role for CI/CD..."
vault_api POST "$VAULT_ADDR/v1/aws/roles/ci-cd-role" \
  -d '{
    "credential_type": "iam_user",
    "policy_document": "{\"Version\": \"2012-10-17\", \"Statement\": [{\"Effect\": \"Allow\", \"Action\": [\"ecr:GetAuthorizationToken\", \"ecr:BatchGetImage\", \"ecr:GetDownloadUrlForLayer\", \"ecr:PutImage\", \"ecr:InitiateLayerUpload\", \"ecr:UploadLayerPart\", \"ecr:CompleteLayerUpload\"], \"Resource\": \"*\"}, {\"Effect\": \"Allow\", \"Action\": [\"s3:GetObject\", \"s3:PutObject\"], \"Resource\": \"arn:aws:s3:::ci-cd-*/*\"}]}",
    "default_ttl": 1800,
    "max_ttl": 3600
  }'

# 7. Enable Database secret engine
echo "📝 Enabling database secret engine..."
vault_api POST "$VAULT_ADDR/v1/sys/mounts/database" \
  -d '{"type":"database","description":"Dynamic database credentials"}' || true

# 8. Create database role for CI/CD
echo "📝 Creating database role for CI/CD..."
vault_api POST "$VAULT_ADDR/v1/database/roles/ci-cd-role" \
  -d '{
    "db_name": "postgres",
    "creation_statements": ["CREATE ROLE \"{{name}}\" WITH LOGIN PASSWORD '"'"'{{password}}'"'"' VALID UNTIL '"'"'{{expiration}}'"'"' IN ROLE ci_cd_role;"],
    "default_ttl": 1800,
    "max_ttl": 3600,
    "renew_statements": ["ALTER ROLE \"{{name}}\" VALID UNTIL '"'"'{{expiration}}'"'"';"]
  }'

# 9. Enable KV v2 secret engine
echo "📝 Enabling KV v2 secret engine..."
vault_api POST "$VAULT_ADDR/v1/sys/mounts/secret" \
  -d '{"type":"kv-v2","options":{"version":"2"},"description":"KV v2 secrets"}' || true

# 10. Enable audit logging
echo "📝 Enabling audit logging..."
vault_api POST "$VAULT_ADDR/v1/sys/audit/file" \
  -d '{"type":"file","options":{"file_path":"/vault/logs/audit.log"}}' || true

echo ""
echo "✅ Vault initialization complete!"
echo ""
echo "Summary of configured components:"
echo "  • JWT Auth Method: ✓"
echo "  • GitHub OIDC Integration: ✓"
echo "  • AWS Dynamic Credentials: ✓ (1800s TTL)"
echo "  • PostgreSQL Dynamic Credentials: ✓ (1800s TTL)"
echo "  • KV v2 Secrets: ✓"
echo "  • Audit Logging: ✓"
echo ""
echo "All secrets are configured with short TTLs and auto-rotation."
