#!/bin/bash

# Script to deploy Kubernetes manifests with secret rotation

set -e

NAMESPACE="${NAMESPACE:-production}"
VAULT_ADDR="${VAULT_ADDR:-http://vault:8200}"
VAULT_TOKEN="${VAULT_TOKEN}"

echo "🚀 Deploying Kubernetes manifests with secret rotation..."
echo "Namespace: $NAMESPACE"
echo "Vault Address: $VAULT_ADDR"
echo ""

# Create namespace if it doesn't exist
kubectl get namespace "$NAMESPACE" > /dev/null 2>&1 || \
  kubectl create namespace "$NAMESPACE"

echo "✓ Namespace '$NAMESPACE' ready"

# Install External Secrets Operator if not already installed
if ! helm list -n external-secrets-system | grep -q external-secrets; then
  echo "📦 Installing External Secrets Operator..."
  
  helm repo add external-secrets https://external-secrets.github.io/external-secrets
  helm repo update
  
  helm install external-secrets \
    external-secrets/external-secrets \
    -n external-secrets-system \
    --create-namespace \
    --values kubernetes/values.yaml
  
  echo "✓ External Secrets Operator installed"
  echo "  Waiting for operator to be ready..."
  kubectl wait --for=condition=ready pod \
    -l app.kubernetes.io/name=external-secrets \
    -n external-secrets-system \
    --timeout=300s
else
  echo "✓ External Secrets Operator already installed"
fi

echo ""

# Configure Kubernetes auth in Vault
if [ -n "$VAULT_TOKEN" ]; then
  echo "🔐 Configuring Vault Kubernetes authentication..."
  
  # Get the Kubernetes host and CA cert
  K8S_HOST=$(kubectl cluster-info | grep 'Kubernetes master' | awk '/https/ {print $NF}' || echo "https://kubernetes.default")
  K8S_CA=$(kubectl get secret -n default -o jsonpath='{.items[0].data.ca\.crt}' | base64 -d)
  K8S_TOKEN=$(kubectl get secret -n default -o jsonpath='{.items[0].data.token}' | base64 -d)
  
  # Configure Kubernetes auth in Vault
  curl -s -X POST \
    -H "X-Vault-Token: $VAULT_TOKEN" \
    -d @- "$VAULT_ADDR/v1/auth/kubernetes/config" << EOF
{
  "kubernetes_host": "$K8S_HOST",
  "kubernetes_ca_cert": "$K8S_CA",
  "token_reviewer_jwt": "$K8S_TOKEN"
}
EOF
  
  echo "✓ Vault Kubernetes authentication configured"
fi

echo ""

# Deploy manifests
echo "📋 Deploying application manifests..."
kubectl apply -f kubernetes/app-deployment.yaml -n "$NAMESPACE"

echo "✓ Manifests deployed"
echo ""

# Wait for secrets to be synced
echo "⏳ Waiting for External Secrets to sync..."
sleep 5

kubectl get externalsecrets -n "$NAMESPACE"

echo ""
echo "✅ Kubernetes deployment complete!"
echo ""
echo "Monitoring:"
echo "  • Pod status: kubectl get pods -n $NAMESPACE"
echo "  • Secrets: kubectl get secrets -n $NAMESPACE"
echo "  • External Secrets status: kubectl get externalsecrets -n $NAMESPACE"
echo "  • Logs: kubectl logs -l app=app -n $NAMESPACE -f"
echo ""
echo "Secrets will be automatically rotated based on configured intervals."
