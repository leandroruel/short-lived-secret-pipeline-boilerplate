# 📚 Documentação - Pipeline CI/CD com Short-Lived Secrets

## 📑 Índice

1. [Visão Geral](#visão-geral)
2. [Arquitetura](#arquitetura)
3. [Setup Local](#setup-local)
4. [GitHub Actions Setup](#github-actions-setup)
5. [Como Funciona](#como-funciona)
6. [Monitoramento](#monitoramento)
7. [Troubleshooting](#troubleshooting)

---

## 🎯 Visão Geral

Este boilerplate implementa um pipeline CI/CD moderno com:

- ✅ **Zero Secrets Permanentes**: Todos os secrets são curta-vida (short-lived)
- ✅ **OIDC Federation**: GitHub Actions → Vault via OIDC (sem chaves armazenadas)
- ✅ **Dynamic Credentials**: AWS, PostgreSQL e outros serviços geram credenciais sob demanda
- ✅ **Auto-Rotation**: Credenciais expiram automaticamente e são rotacionadas
- ✅ **Auditabilidade**: Todo acesso é registrado em logs de auditoria
- ✅ **RBAC**: Controle granular de acesso baseado em roles

### Fluxo Resumido

```
Developer Push
    ↓
GitHub Actions Workflow
    ↓
OIDC Token (GitHub)
    ↓
JWT Auth (Vault)
    ↓
Dynamic Secrets (AWS, DB, etc)
    ↓
Pipeline Executa com Credenciais Temporárias
    ↓
Credenciais Expiram Automaticamente
```

---

## 🏗️ Arquitetura

### Componentes

#### 1. **Vault** (Secret Management)
- OIDC discovery via GitHub
- Dynamic secret engines (AWS, Database, Kubernetes)
- Audit logging obrigatório
- TTL configurável por tipo de secret

#### 2. **GitHub Actions** (CI/CD)
- Workflow dispatcher baseado em eventos
- OIDC token gerado automaticamente
- Não armazena credenciais
- Suporta matrix builds e parallelização

#### 3. **Terraform** (Infrastructure as Code)
- Provisiona todo o setup do Vault
- Configura roles, policies e engines
- Idempotente e reproducível

#### 4. **Kubernetes** (Runtime)
- External Secrets Operator sincroniza secrets
- Pods recebem credenciais rotacionadas automaticamente
- PDB e HPA para alta disponibilidade

---

## 🚀 Setup Local

### Pré-requisitos

- Docker & Docker Compose
- Terraform >= 1.0
- kubectl
- Vault CLI (opcional)

### 1. Iniciar Vault e PostgreSQL

```bash
# Clone o repositório
git clone <repo-url>
cd vault-mint-secret-boilerplate

# Inicie os serviços
docker-compose up -d

# Verifique se Vault está rodando
curl http://localhost:8200/v1/sys/health | jq

# Verifique PostgreSQL
docker-compose exec postgres psql -U admin -c "SELECT 1"
```

### 2. Configurar Vault

```bash
# Defina variáveis de ambiente
export VAULT_ADDR="http://localhost:8200"
export VAULT_TOKEN="dev-root-token"

# Torne os scripts executáveis
chmod +x scripts/*.sh

# Inicialize o Vault com todas as configurações
scripts/init-vault.sh

# Verifique a configuração
vault auth list
vault secrets list
```

### 3. Configurar Terraform

```bash
# Entre no diretório Terraform
cd terraform

# Copie o arquivo de exemplo
cp terraform.tfvars.example terraform.tfvars

# Edite com suas credenciais
nano terraform.tfvars

# Aplique a configuração
terraform init
terraform plan
terraform apply
```

### 4. Testar Rotação de Credentials (Local)

```bash
# Para testar localmente, você precisa de um JWT válido
# Em GitHub Actions, isso é automático

# Teste a auditoria
scripts/audit-credentials.sh

# Teste a rotação (requer JWT)
TEST_JWT="<seu-jwt-token>" scripts/test-rotation.sh
```

---

## 🔐 GitHub Actions Setup

### 1. Configurar OIDC no GitHub

GitHub já fornece OIDC tokens automaticamente. Não há configuração extra necessária!

### 2. Configurar Vault para OIDC

Já está incluído no `scripts/init-vault.sh`. Mas você pode configurar manualmente:

```bash
# Enable JWT auth
vault auth enable jwt

# Configure para GitHub
vault write auth/jwt/config \
  oidc_discovery_url="https://token.actions.githubusercontent.com" \
  oidc_client_id="sts.123456789012.amazonaws.com" \
  bound_issuer="https://token.actions.githubusercontent.com"

# Crie role para GitHub Actions
vault write auth/jwt/role/github-actions \
  bound_audiences="sts.123456789012.amazonaws.com" \
  bound_subject="repo:seu-org/seu-repo:*" \
  user_claim="actor" \
  policies="ci-cd-policy" \
  ttl=1h max_ttl=24h
```

### 3. Configurar Secrets no GitHub

No repositório GitHub, adicione esses secrets:

```
VAULT_ADDR = "https://vault.seu-dominio.com"
VAULT_NAMESPACE = "seu-namespace" (opcional)
AWS_ACCOUNT_ID = "123456789012"
KUBECONFIG = "<base64-encoded-kubeconfig>"
```

### 4. Disparar Pipeline

```bash
# Push para main dispara automaticamente
git push origin main

# Ou dispare manualmente via Actions
```

---

## ⚙️ Como Funciona

### Fluxo de Autenticação

```
1. GitHub Actions inicia
   ↓
2. GitHub emite JWT com OIDC_TOKEN
   ↓
3. GitHub Actions envia JWT para Vault
   ↓
4. Vault valida JWT usando OIDC discovery
   ↓
5. Vault emite short-lived Vault Token
   ↓
6. GitHub Actions usa Token para requisitar credentials
   ↓
7. Vault emite AWS/DB credentials com TTL
   ↓
8. GitHub Actions usa credentials no job
   ↓
9. Ao final, credentials expiram automaticamente
```

### TTL (Time-to-Live) Padrão

| Tipo | TTL | Max TTL |
|------|-----|---------|
| Vault Token | 1h | 24h |
| AWS Creds | 30m | 1h |
| DB Creds | 30m | 1h |
| API Tokens | 1h | 24h |

### Renovação e Rotação

- **Renovação**: Estende o TTL de uma credencial existente
- **Rotação**: Descarta credencial antiga e emite nova

```bash
# Renovar um credential (TTL ainda válido)
vault lease renew aws/creds/ci-cd-role/lease_id

# Revogar imediatamente
vault lease revoke aws/creds/ci-cd-role/lease_id

# Revogar tudo sob um path
vault lease revoke -prefix aws/creds/ci-cd-role/
```

---

## 📊 Monitoramento

### Verificar Credentials Ativos

```bash
# Listar todos os leases ativos
vault list aws/leases/creds/ci-cd-role
vault list database/leases/creds/ci-cd-role

# Ver detalhes de um lease
vault read aws/leases/creds/ci-cd-role/<lease-id>
```

### Auditar Acesso

```bash
# Ver audit logs
tail -f docker_vault_logs:/vault/logs/audit.log

# Ou via API
curl -H "X-Vault-Token: $VAULT_TOKEN" \
  http://vault:8200/v1/sys/audit

# Filtrar eventos
grep "ci-cd-role" /vault/logs/audit.log
```

### Alerts e Monitoramento

Configure alerts para:

- ❌ Falhas de autenticação OIDC
- ⚠️ Acessos negados (403)
- 🔄 Rotações de credentials
- 🚨 Revogações de credentials

```bash
# Exemplo: Monitorar falhas
grep '"error"' /vault/logs/audit.log | tail -20
```

---

## 🔧 Troubleshooting

### Erro: "permission denied"

**Problema**: Token não tem permissão para acessar um secret.

**Solução**:
```bash
# Verifique a política
vault read auth/jwt/role/github-actions

# Verifique permissões
vault policy read ci-cd-policy

# Renovar políticas
terraform apply
```

### Erro: "invalid JWT"

**Problema**: OIDC token expirou ou é inválido.

**Solução**:
```bash
# Verifique configuração OIDC
vault read auth/jwt/config

# Limpe cache (se houver)
vault lease revoke -prefix auth/jwt
```

### Erro: "no active dynamic credentials"

**Problema**: Secret engine não está configurado corretamente.

**Solução**:
```bash
# Verifique secrets mounted
vault secrets list

# Remonte se necessário
vault secrets disable aws
vault secrets enable aws
vault write aws/config/root \
  access_key=YOUR_KEY \
  secret_key=YOUR_SECRET
```

### Kubernetes Secrets não sincronizando

**Problema**: External Secrets Operator não está sincronizando.

**Solução**:
```bash
# Verifique ESO está rodando
kubectl get pods -n external-secrets-system

# Verifique SecretStore
kubectl describe secretstore vault-backend -n production

# Veja logs do ESO
kubectl logs -n external-secrets-system -l app=external-secrets -f

# Forçe sincronização
kubectl annotate externalsecret db-credentials \
  force-sync="$(date +%s)" -n production --overwrite
```

### Credenciais expirando cedo

**Problema**: Credentials expiram antes do esperado.

**Solução**:
```bash
# Aumente TTL no Terraform
# Edite database-secret-backend-role com max_ttl maior

# Ou manualmente
vault write database/roles/ci-cd-role \
  default_ttl=3600 \
  max_ttl=7200
```

---

## 📝 Logs e Auditoria

### Estrutura de Logs

```json
{
  "time": "2024-05-21T10:30:45.123456789Z",
  "type": "request",
  "auth": {
    "client_token": "hmac-sha256:...truncated...",
    "accessor": "jwt_xxxx",
    "display_name": "github-actions",
    "policies": ["ci-cd-policy"],
    "token_policies": ["ci-cd-policy"]
  },
  "request": {
    "id": "1234-5678-90ab-cdef",
    "operation": "GET",
    "path": "aws/creds/ci-cd-role",
    "data": {}
  },
  "response": {
    "data": {
      "access_key": "ASIAZ...",
      "secret_key": "***",
      "ttl": 1800
    }
  }
}
```

### Análise de Logs

```bash
# Contar requisições por tipo
jq '.auth.display_name' /vault/logs/audit.log | sort | uniq -c

# Ver apenas falhas
jq 'select(.response.auth == null or .response.data == null)' /vault/logs/audit.log

# Exports para análise
jq -s '.' /vault/logs/audit.log > audit-report.json
```

---

## 🎓 Próximas Steps

1. **Integração com AWS IAM**: Adicionar external ID para ainda mais segurança
2. **Backup de Secrets**: Configurar backup automático do Vault
3. **Multi-Region**: Setup de Vault com replicação entre regiões
4. **Compliance**: Implementar retenção de logs conforme regulamentações
5. **Secrets Scanning**: Integrar ferramentas como TruffleHog em CI/CD

---

## 📞 Suporte

Para dúvidas ou problemas:

1. Verifique os logs: `docker-compose logs -f vault`
2. Consulte audit logs: `/vault/logs/audit.log`
3. Teste manualmente: `scripts/test-rotation.sh`
4. Veja Vault docs: https://www.vaultproject.io/docs
