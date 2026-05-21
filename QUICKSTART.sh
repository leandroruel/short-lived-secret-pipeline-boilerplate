#!/bin/bash

# Atualizar permissões dos scripts
chmod +x scripts/*.sh
chmod +x kubernetes/deploy.sh
chmod +x setup.sh

echo "✅ Scripts são executáveis"
echo ""
echo "Comandos disponíveis:"
echo ""
echo "Desenvolvimento:"
echo "  make help              - Mostrar todos os comandos"
echo "  make setup             - Setup inicial do projeto"
echo "  make dev               - Iniciar ambiente de desenvolvimento"
echo ""
echo "Local:"
echo "  make local-up          - Inicia Vault e PostgreSQL"
echo "  make local-down        - Para os serviços"
echo "  make init-vault        - Inicializa Vault"
echo "  make test-rotation     - Testa rotação de credentials"
echo "  make audit             - Relatório de auditoria"
echo ""
echo "Kubernetes:"
echo "  make k8s-deploy        - Deploy para Kubernetes"
echo "  make k8s-status        - Status do deployment"
echo "  make k8s-logs          - Logs da aplicação"
echo ""
echo "Terraform:"
echo "  make tf-plan           - Terraform plan"
echo "  make tf-apply          - Terraform apply"
echo ""
echo "📚 Documentação:"
echo "  • README.md - Visão geral"
echo "  • docs/GETTING_STARTED.md - Guia passo a passo"
echo "  • docs/ARCHITECTURE.md - Arquitetura detalhada"
echo "  • docs/APP_EXAMPLE.md - Exemplo de aplicação"
