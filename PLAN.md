# Pipeline CI/CD Moderna com Short-Lived Tokens e Secret Federation

## Objetivo

Construir uma pipeline CI/CD moderna baseada em:
- OIDC Federation
- short-lived credentials
- dynamic secrets
- zero long-lived secrets
- deploy automatizado
- auditabilidade
- RBAC

A ideia é que:
- pipelines nunca armazenem secrets permanentes
- tudo seja emitido sob demanda
- credenciais expirem automaticamente
- acesso seja granular e rastreável

---

# Arquitetura Final

```text
Developer Push
      ↓
GitHub Actions
      ↓
OIDC JWT
      ↓
Vault JWT Auth
      ↓
Dynamic Secrets
 ├── AWS STS
 ├── PostgreSQL creds
 ├── Kubernetes token
 └── API tokens
      ↓
Terraform / Helm / Deploy
      ↓
Kubernetes Cluster
```

---

# Stack Recomendada

## CI/CD

- GitHub Actions

## Secret Management

- HashiCorp Vault

## Infra

- Terraform

## Kubernetes

- Kubernetes
- Helm

## Secret Sync

- External Secrets Operator

---

# FASE 1 — Foundation

## Objetivo

Criar a base da infra e identidade federada.

## Entregas

### 1. Repositório infra

Estrutura:

```text
infra/
├── terraform/
├── vault/
├── kubernetes/
├── github-actions/
└── docs/
```

### 2. Provisionar Vault

Inicialmente:
- Docker Compose
- depois Kubernetes

Features:
- audit logs
- raft storage
- TLS

### 3. Configurar GitHub OIDC

Criar:
- GitHub OIDC provider
- Vault JWT auth backend

Fluxo:

```text
GitHub → JWT → Vault
```

### 4. Criar roles de CI

Exemplo:

```text
ci-read-secrets
ci-deploy-staging
ci-deploy-production
```

Restrições:
- repo
- branch
- environment

## Critério de sucesso

Pipeline consegue:
- autenticar no Vault
- sem secrets hardcoded
- obter token temporário

---

# FASE 2 — Dynamic Secrets

## Objetivo

Eliminar secrets permanentes.

## Entregas

### 1. AWS Dynamic Credentials

Vault integra com:
- AWS STS

Pipeline recebe:
- temporary IAM credentials

TTL:
- 15 min

### 2. PostgreSQL Dynamic Users

Vault cria:
- usuário efêmero
- senha efêmera

Automaticamente:
- expira
- revoga

### 3. Kubernetes Auth

Vault emite:
- Kubernetes service tokens

## Estrutura Vault

```text
secret/
database/
aws/
kubernetes/
auth/jwt/
```

## Critério de sucesso

Nenhuma credencial persistente:
- no GitHub
- no repo
- em env files

---

# FASE 3 — Kubernetes Integration

## Objetivo

Secret delivery segura dentro do cluster.

## Entregas

### 1. External Secrets Operator

Fluxo:

```text
Vault
  ↓
External Secrets
  ↓
Kubernetes Secrets
```

### 2. Secret rotation automática

Rotação:
- DB creds
- API tokens
- cloud credentials

### 3. Namespaces isolados

Separar:
- staging
- production
- observability
- operators

### 4. RBAC

Permissões mínimas.

## Critério de sucesso

Pods conseguem:
- consumir secrets dinamicamente
- sem secrets no git

---

# FASE 4 — Secure Deploy Pipeline

## Objetivo

Pipeline production-grade.

## Stages

### 1. Validate

- lint
- unit tests
- SAST
- dependency scan

Ferramentas:
- Trivy
- Semgrep

### 2. Build

- Docker build
- SBOM generation
- image signing

Ferramentas:
- Cosign

### 3. Push

Registry:
- GitHub Container Registry
ou
- Amazon ECR

### 4. Deploy

Deploy via:
- Helm
- ArgoCD

### 5. Verify

- smoke tests
- health checks
- rollback automático

---

# FASE 5 — Observability & Audit

## Objetivo

Rastreabilidade completa.

## Entregas

### Logs

- Vault audit logs
- GitHub Actions logs
- Kubernetes audit logs

### Monitoring

- Prometheus
- Grafana

### SIEM futuro

- OpenSearch
- Loki
- Datadog
- Splunk

---

# Estrutura dos Repositórios

## Infra

```text
hyperwood-infra
```

## Apps

```text
hyperwood-api
hyperwood-platform
hyperwood-operator-dashboard
```

## GitHub Environments

```text
development
staging
production
```

Cada um com:
- policies
- reviewers
- deploy restrictions

---

# Fluxo Completo da Pipeline

```text
git push
   ↓
GitHub Actions
   ↓
OIDC token
   ↓
Vault auth/jwt/login
   ↓
Vault issues temporary creds
   ↓
Terraform / Helm
   ↓
Deploy Kubernetes
   ↓
Secrets injected dynamically
```

---

# Estrutura Recomendada de Workflows

```text
.github/workflows/

ci.yml
cd-staging.yml
cd-production.yml
security-scan.yml
rollback.yml
```

---

# Roadmap Técnico

## Semana 1

- Vault local
- GitHub OIDC
- JWT auth

## Semana 2

- AWS federation
- dynamic credentials
- Terraform bootstrap

## Semana 3

- Kubernetes
- External Secrets
- Helm deploy

## Semana 4

- observability
- rollback
- image signing
- security scanning

---

# Erros Comuns

## 1. Misturar environments

Nunca compartilhe:
- roles
- namespaces
- secrets

## 2. TTL muito alto

Evite:
- tokens >24h

## 3. Secrets em logs

Sempre mascarar:
- stdout
- debug mode

## 4. Usar root tokens Vault

Nunca em pipeline.

---

# Evolução Futura

## SPIFFE/SPIRE

Workload identity real.

## Service Mesh

- Istio
- Linkerd

## mTLS automático

Comunicação interna segura.

## Policy-as-Code

- Open Policy Agent

---

# Resultado Esperado

Ao final você terá:
- pipeline moderna
- zero trust-ish
- credenciais efêmeras
- rotação automática
- deploy seguro
- auditabilidade
- RBAC forte
- infraestrutura escalável

Esse tipo de arquitetura já te coloca próximo do padrão usado em empresas cloud-native maduras.
