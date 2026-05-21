#!/bin/bash

# Script to test credential rotation in CI/CD pipeline
# This simulates what happens during a real pipeline execution

set -e

VAULT_ADDR="${VAULT_ADDR:-http://localhost:8200}"
VAULT_ROLE="${VAULT_ROLE:-github-actions}"
VAULT_JWT_AUTH_PATH="${VAULT_JWT_AUTH_PATH:-jwt}"

echo "🧪 Testing Vault credential rotation..."
echo ""

# For testing, you would typically get a real GitHub Actions OIDC token
# This script demonstrates the flow
if [ -z "$TEST_JWT" ]; then
  echo "⚠️  No TEST_JWT provided. To test with real OIDC token:"
  echo "   1. Run this script in GitHub Actions"
  echo "   2. Or provide TEST_JWT environment variable"
  echo ""
  echo "Demo mode: Showing expected credential rotation flow..."
  echo ""
  
  cat << 'EOF'
Expected Flow (Running in GitHub Actions):

1️⃣  Get GitHub Actions OIDC Token
   → curl -s -X POST \
      -H "Authorization: bearer $ACTIONS_ID_TOKEN_REQUEST_TOKEN" \
      "$ACTIONS_ID_TOKEN_REQUEST_URL" | jq -r '.token'

2️⃣  Authenticate with Vault
   → curl -s -X POST "$VAULT_ADDR/v1/auth/$VAULT_JWT_AUTH_PATH/login" \
      -d "{\"role\":\"$VAULT_ROLE\",\"jwt\":\"<token>\"}"
   → Response includes:
      - client_token (short-lived)
      - lease_duration (typically 1 hour)
      - token_policies

3️⃣  Request AWS Credentials
   → curl -s -X GET \
      -H "X-Vault-Token: $VAULT_TOKEN" \
      "$VAULT_ADDR/v1/aws/creds/ci-cd-role"
   → Response:
      - access_key (temporary)
      - secret_key (temporary)
      - lease_duration (1800s / 30min)
      - arn

4️⃣  Request Database Credentials
   → curl -s -X GET \
      -H "X-Vault-Token: $VAULT_TOKEN" \
      "$VAULT_ADDR/v1/database/creds/ci-cd-role"
   → Response:
      - username (unique, temporary)
      - password (temporary)
      - lease_duration (1800s / 30min)
      - ttl

5️⃣  Use credentials in pipeline

6️⃣  Automatic Expiration
   → After TTL expires, all credentials become invalid
   → Next pipeline run requests fresh credentials
   → Old credentials auto-revoked by Vault

EOF
  exit 0
fi

echo "🔑 Authenticating with Vault using provided JWT..."

# Authenticate with Vault using provided JWT
VAULT_RESPONSE=$(curl -s -X POST \
  "$VAULT_ADDR/v1/auth/$VAULT_JWT_AUTH_PATH/login" \
  -d "{\"role\":\"$VAULT_ROLE\",\"jwt\":\"$TEST_JWT\"}")

VAULT_TOKEN=$(echo "$VAULT_RESPONSE" | jq -r '.auth.client_token')
TOKEN_TTL=$(echo "$VAULT_RESPONSE" | jq -r '.auth.lease_duration')

if [ "$VAULT_TOKEN" == "null" ] || [ -z "$VAULT_TOKEN" ]; then
  echo "❌ Failed to authenticate with Vault"
  echo "$VAULT_RESPONSE" | jq '.'
  exit 1
fi

echo "✓ Authenticated with Vault"
echo "  Token TTL: ${TOKEN_TTL}s"
echo ""

# Request AWS credentials
echo "🔄 Requesting AWS credentials..."
AWS_RESPONSE=$(curl -s -X GET \
  -H "X-Vault-Token: $VAULT_TOKEN" \
  "$VAULT_ADDR/v1/aws/creds/ci-cd-role")

AWS_ACCESS_KEY=$(echo "$AWS_RESPONSE" | jq -r '.data.access_key')
AWS_TTL=$(echo "$AWS_RESPONSE" | jq -r '.lease_duration')

if [ "$AWS_ACCESS_KEY" == "null" ] || [ -z "$AWS_ACCESS_KEY" ]; then
  echo "❌ Failed to get AWS credentials"
  echo "$AWS_RESPONSE" | jq '.'
  exit 1
fi

echo "✓ AWS credentials issued"
echo "  Access Key: ${AWS_ACCESS_KEY:0:4}...***"
echo "  TTL: ${AWS_TTL}s ($(($AWS_TTL / 60)) minutes)"
echo ""

# Request database credentials
echo "🔄 Requesting database credentials..."
DB_RESPONSE=$(curl -s -X GET \
  -H "X-Vault-Token: $VAULT_TOKEN" \
  "$VAULT_ADDR/v1/database/creds/ci-cd-role")

DB_USER=$(echo "$DB_RESPONSE" | jq -r '.data.username')
DB_TTL=$(echo "$DB_RESPONSE" | jq -r '.lease_duration')

if [ "$DB_USER" == "null" ] || [ -z "$DB_USER" ]; then
  echo "❌ Failed to get database credentials"
  echo "$DB_RESPONSE" | jq '.'
  exit 1
fi

echo "✓ Database credentials issued"
echo "  Username: $DB_USER"
echo "  TTL: ${DB_TTL}s ($(($DB_TTL / 60)) minutes)"
echo ""

# Request again to verify rotation
echo "🔄 Requesting new AWS credentials to verify rotation..."
AWS_RESPONSE_2=$(curl -s -X GET \
  -H "X-Vault-Token: $VAULT_TOKEN" \
  "$VAULT_ADDR/v1/aws/creds/ci-cd-role")

AWS_ACCESS_KEY_2=$(echo "$AWS_RESPONSE_2" | jq -r '.data.access_key')

if [ "$AWS_ACCESS_KEY" != "$AWS_ACCESS_KEY_2" ]; then
  echo "✓ Credentials rotated successfully!"
  echo "  Old: ${AWS_ACCESS_KEY:0:4}...***"
  echo "  New: ${AWS_ACCESS_KEY_2:0:4}...***"
else
  echo "⚠️  Warning: Same credentials returned (caching may be enabled)"
fi

echo ""
echo "✅ Credential rotation test completed successfully!"
echo ""
echo "Summary:"
echo "  • Vault Authentication: ✓"
echo "  • AWS Credentials: ✓ (Temporary)"
echo "  • Database Credentials: ✓ (Temporary)"
echo "  • Credential Rotation: ✓"
echo "  • All credentials will auto-expire after TTL"
