# 🔐 Vault Mint Secret Boilerplate

> Pipeline CI/CD moderna com **zero secrets permanentes** — tudo é short-lived e rotacionado automaticamente.

![License](https://img.shields.io/badge/License-MIT-blue.svg)
![Vault](https://img.shields.io/badge/Vault-1.15+-green.svg)
![Terraform](https://img.shields.io/badge/Terraform-1.0+-purple.svg)
![Kubernetes](https://img.shields.io/badge/Kubernetes-1.24+-blue.svg)

## ✨ Features

- 🔒 **Zero Permanent Secrets**: Todos os secrets são curta-vida
- 🔄 **Auto-Rotation**: Credentials rotacionam automaticamente
- 🪪 **OIDC Federation**: GitHub Actions → Vault sem chaves armazenadas
- 🚀 **Dynamic Credentials**: AWS, PostgreSQL, Kubernetes sob demanda
- 📊 **Audit Logging**: Todo acesso é registrado e rastreável
- 🏗️ **Infrastructure as Code**: Terraform para setup reproducível
- ⚡ **Production Ready**: Configuração para Kubernetes com HA

## 🎯 O Problema

Pipelines CI/CD tradicionais armazenam secrets permanentes:
- ❌ Chaves de acesso estáticas
- ❌ Tokens que nunca expiram
- ❌ Difícil rotação sem downtime
- ❌ Risco de vazamento crescente com o tempo
- ❌ Auditoria limitada

## ✅ A Solução

```
GitHub OIDC Token
         ↓
Vault JWT Auth
         ↓
Dynamic Credentials (1h TTL)
         ↓
Pipeline Executa
         ↓
Credentials Expiram Automaticamente
```

## 🚀 Quick Start

### Local Development

```bash
# Clone o projeto
git clone <repo-url>
cd vault-mint-secret-boilerplate

# Inicie os serviços
docker-compose up -d

# Configure o Vault
scripts/init-vault.sh

# Verifique se está funcionando
curl http://localhost:8200/v1/sys/health | jq

# Veja o painel do Vault
open http://localhost:8200/ui
```

### GitHub Actions

1. Add repository secrets:
   ```
   VAULT_ADDR = https://vault.seu-dominio.com
   AWS_ACCOUNT_ID = 123456789012
   ```

2. Push para `main`:
   ```bash
   git push origin main
   ```

3. GitHub Actions automaticamente:
   - Solicita OIDC token
   - Autentica com Vault
   - Obtém AWS credentials temporárias
   - Obtém DB credentials temporárias
   - Executa pipeline
   - Credentials expiram automaticamente

## 📦 Estrutura

```
vault-mint-secret-boilerplate/
├── terraform/                    # Infraestrutura como código
│   ├── main.tf                  # Configuração do Vault
│   ├── variables.tf             # Variáveis
│   └── outputs.tf               # Outputs
│
├── .github/workflows/           # GitHub Actions
│   ├── deploy.yml               # Deploy principal
│   └── secret-rotation-check.yml # Validação de rotação
│
├── vault/                       # Configuração Vault
│   ├── server.hcl              # Config do server
│   └── init-db.sql             # Setup PostgreSQL
│
├── kubernetes/                  # Kubernetes manifests
│   ├── app-deployment.yaml     # Deployment com ESO
│   ├── values.yaml             # Helm values
│   └── deploy.sh               # Script de deploy
│
├── scripts/                     # Utilitários
│   ├── init-vault.sh           # Inicializa Vault
│   ├── test-rotation.sh        # Testa rotação
│   └── audit-credentials.sh    # Audita credentials
│
├── docs/                        # Documentação
│   ├── GETTING_STARTED.md      # Guia de início
│   └── ARCHITECTURE.md         # Arquitetura detalhada
│
└── docker-compose.yml          # Local dev environment
```

## 🔐 Fluxo de Autenticação

```
1. GitHub Actions inicia
   └─> OIDC Token emitido por GitHub

2. Token enviado para Vault
   └─> Vault valida assinatura OIDC

3. Vault emite short-lived token
   └─> TTL: 1 hora (renovável)

4. Requisita AWS credentials
   └─> AWS STS gera access/secret keys (30min TTL)

5. Requisita DB credentials
   └─> PostgreSQL cria user temporário (30min TTL)

6. Pipeline executa
   └─> Usa credentials temporárias

7. Credentials expiram
   └─> Nada pra fazer, automaticamente revogado
```

## 📊 Configuração de TTL

| Componente | TTL | Max TTL | Renovável |
|-----------|-----|---------|-----------|
| OIDC JWT | 5m | - | Não |
| Vault Token | 1h | 24h | Sim |
| AWS Credentials | 30m | 1h | Não |
| DB Credentials | 30m | 1h | Não |
| K8s Token | 24h | 24h | Sim |

## 🛠️ Ferramentas

- **Vault**: Secret management e dynamic credentials
- **Terraform**: Infrastructure as Code
- **GitHub Actions**: CI/CD pipeline
- **Kubernetes**: Runtime + External Secrets Operator
- **PostgreSQL**: Database para test credentials
- **Docker**: Containerização

## 📚 Documentação

- [Getting Started Guide](docs/GETTING_STARTED.md) - Setup passo a passo
- [Architecture Deep Dive](docs/ARCHITECTURE.md) - Detalhes técnicos
- [Troubleshooting](docs/GETTING_STARTED.md#-troubleshooting) - Soluções comuns

## 🔍 Monitoring & Audit

Todos os acessos são auditados:

```bash
# Ver audit logs
tail -f vault-logs:/vault/logs/audit.log

# Contar requests por tipo
jq '.auth.display_name' audit.log | sort | uniq -c

# Ver apenas erros
jq 'select(.response == null)' audit.log

# Exportar para análise
jq -s '.' audit.log > audit-report.json
```

## 🚀 Production Deployment

Para produção:

1. **Setup Vault HA**
   ```bash
   # Use auto-unseal com AWS KMS
   # Configure replicação entre regiões
   terraform apply -var="enable_ha=true"
   ```

2. **Configure OIDC no GitHub**
   ```bash
   scripts/init-vault.sh
   ```

3. **Deploy Kubernetes com ESO**
   ```bash
   cd kubernetes
   ./deploy.sh
   ```

4. **Setup Monitoring**
   ```bash
   # Configure Prometheus para Vault
   # Setup alerts para failed auth
   # Monitor credential usage
   ```

## 🔒 Security Best Practices

✅ **Implementadas**
- OIDC federation (sem secrets estáticos)
- Dynamic credentials com auto-expiration
- Short TTLs (30min para credentials)
- Audit logging obrigatório
- RBAC granular
- Revogação imediata possível
- Isolamento de network

⚠️ **Recomendações Adicionais**
- Configure firewall rules
- Use TLS/mTLS entre componentes
- Implemente network policies
- Setup network segmentation
- Configure encryption em repouso
- Implemente secrets scanning em CI/CD

## 🤝 Contributing

Contribuições são bem-vindas!

1. Fork o projeto
2. Crie uma feature branch
3. Commit suas mudanças
4. Push para o branch
5. Abra um Pull Request

## 📄 License

MIT License - veja [LICENSE](LICENSE) para detalhes.

## 🙋 Suporte

- 📖 Leia a [documentação](docs/)
- 🐛 Abra uma [issue](https://github.com/seu-repo/issues)
- 💬 Discuta em [discussions](https://github.com/seu-repo/discussions)

## 🎓 Recursos

- [HashiCorp Vault Documentation](https://www.vaultproject.io/docs)
- [GitHub Actions OIDC](https://docs.github.com/en/actions/deployment/security-hardening-your-deployments/about-security-hardening-with-openid-connect)
- [External Secrets Operator](https://external-secrets.io/)
- [Terraform AWS Provider](https://registry.terraform.io/providers/hashicorp/aws/latest/docs)
- [Kubernetes Security Best Practices](https://kubernetes.io/docs/concepts/security/)

---

<div align="center">

**Construído com ❤️ para pipeline CI/CD segura e moderna**

⭐ Se isso foi útil, considere dar uma star! 

</div>
