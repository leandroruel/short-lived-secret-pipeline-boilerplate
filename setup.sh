#!/bin/bash

# Make all shell scripts executable
chmod +x scripts/*.sh
chmod +x kubernetes/deploy.sh

echo "✅ Project setup complete!"
echo ""
echo "📚 Next steps:"
echo ""
echo "1. Read the documentation:"
echo "   • docs/GETTING_STARTED.md - Setup e uso"
echo "   • docs/ARCHITECTURE.md - Detalhes de arquitetura"
echo ""
echo "2. Setup local (development):"
echo "   docker-compose up -d"
echo "   scripts/init-vault.sh"
echo ""
echo "3. Configure GitHub (production):"
echo "   • Set VAULT_ADDR secret in GitHub"
echo "   • Configure OIDC trusted relationship in Vault"
echo "   • Update terraform.tfvars with your credentials"
echo ""
echo "4. Deploy infrastructure:"
echo "   cd terraform"
echo "   terraform init"
echo "   terraform plan"
echo "   terraform apply"
echo ""
echo "5. Test locally:"
echo "   scripts/test-rotation.sh"
echo "   scripts/audit-credentials.sh"
echo ""
echo "Happy deploying! 🚀"
