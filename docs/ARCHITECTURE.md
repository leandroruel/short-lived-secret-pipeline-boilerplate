# 🏗️ Arquitetura - Pipeline CI/CD com Short-Lived Secrets

## Visão Geral da Arquitetura

```
┌─────────────────────────────────────────────────────────────────────────┐
│                         GitHub Repository                               │
├─────────────────────────────────────────────────────────────────────────┤
│  • Code                                                                 │
│  • Workflows                                                            │
│  • Terraform                                                            │
│  • Kubernetes Manifests                                                 │
└────────────────┬──────────────────────────────────────────────────────────┘
                 │
                 │ push / workflow_dispatch
                 ▼
        ┌────────────────────┐
        │ GitHub Actions     │
        │ • OIDC Enabled     │
        │ • Build Job        │
        │ • Deploy Job       │
        │ • Test Job         │
        └────────┬───────────┘
                 │
                 │ Request OIDC Token
                 ▼
        ┌────────────────────┐
        │ GitHub OIDC Server │
        │ (token.actions.*)  │
        │ • Issues JWT       │
        │ • Signed Token     │
        └────────┬───────────┘
                 │
                 │ OIDC JWT
                 ▼
        ┌────────────────────┐          ┌─────────────────────┐
        │   HashiCorp Vault  │◄────────│ Terraform Config    │
        ├────────────────────┤          └─────────────────────┘
        │ Auth Methods:      │
        │ • JWT/OIDC         │  ┌─────────────────────────────┐
        │ • Kubernetes       │  │ Secret Engines:             │
        │ • AWS             │  │ • AWS (Dynamic Creds)       │
        │                    │  │ • Database (Dynamic Users)  │
        │ Policies:          │  │ • KV v2 (Static Secrets)    │
        │ • ci-cd-policy    │  │ • SSH OTP                   │
        │                    │  └─────────────────────────────┘
        │ Storage:           │
        │ • Raft             │  ┌─────────────────────────────┐
        │ • Audit Logging    │  │ TTL Configuration:          │
        │ • High Availability│  │ • Vault Token: 1h           │
        │                    │  │ • AWS Creds: 30m            │
        │                    │  │ • DB Creds: 30m             │
        │                    │  │ • API Tokens: 1h            │
        │                    │  └─────────────────────────────┘
        └────────┬──────────────────────┬──────────────────────┘
                 │                      │
                 │ Vault Token          │ Credentials
                 ▼                      ▼
        ┌────────────────────┐  ┌─────────────────┐
        │ GitHub Actions Job │  │ AWS STS         │
        │ (CI/CD Pipeline)   │  │ • Access Key    │
        │ • Build Container  │  │ • Secret Key    │
        │ • Deploy Container │  │ • Session Token │
        │ • Test Container   │  └─────────────────┘
        │                    │
        │ Env Vars:          │  ┌──────────────────┐
        │ • AWS_ACCESS_*     │  │ PostgreSQL       │
        │ • DB_USER          │  │ • Username       │
        │ • DB_PASSWORD      │  │ • Password       │
        │ • K8S_TOKEN        │  │ • Connection URL │
        └────────┬───────────┘  └──────────────────┘
                 │
                 │ Build & Push Docker Image
                 ▼
        ┌─────────────────────┐
        │ AWS ECR             │
        │ • Docker Images     │
        │ • Image Tags        │
        │ • Image Scanning    │
        └────────┬────────────┘
                 │
                 │ Deploy Image
                 ▼
        ┌─────────────────────┐
        │ Kubernetes Cluster  │
        ├─────────────────────┤
        │ • External Secrets  │
        │   Operator          │
        │                     │
        │ ┌─────────────────┐ │
        │ │ Production NS   │ │
        │ │ • Deployment    │ │
        │ │ • Services      │ │
        │ │ • Secrets       │ │
        │ │ • ConfigMaps    │ │
        │ │ • HPA           │ │
        │ │ • PDB           │ │
        │ └─────────────────┘ │
        └─────────────────────┘
```

## Fluxo Detalhado de Autenticação

```
1. Developer Triggers Pipeline
   └─> git push origin main
      └─> GitHub receives commit

2. GitHub Actions Workflow Starts
   ├─> Matrix build: [linux, macos, windows]
   ├─> Environment variables loaded
   └─> Permissions: id-token: write

3. Request OIDC Token
   Request:
   ├─> Authorization: Bearer $ACTIONS_ID_TOKEN_REQUEST_TOKEN
   ├─> GET $ACTIONS_ID_TOKEN_REQUEST_URL
   └─> timeout: 5m

   Response:
   ├─> JWT Token (audience: sts.123456789012.amazonaws.com)
   ├─> Signed by GitHub
   ├─> Contains:
   │   ├─> actor: github-username
   │   ├─> repo: owner/repo-name
   │   ├─> ref: refs/heads/main
   │   ├─> iat: issued-at
   │   └─> exp: expiration (5min)
   └─> TTL: 5 minutes

4. Authenticate with Vault via JWT
   Request:
   ├─> POST /v1/auth/jwt/login
   ├─> Body: {"role":"github-actions","jwt":"<token>"}
   └─> Headers: Content-Type: application/json

   Vault Processing:
   ├─> Validate JWT signature using OIDC discovery
   ├─> Check audience matches
   ├─> Check subject matches bound policy
   ├─> Check issuer is trusted
   └─> Generate Vault token

   Response:
   ├─> client_token (short-lived)
   ├─> accessor
   ├─> policies: ["ci-cd-policy"]
   ├─> lease_duration: 3600 (1 hour)
   ├─> auth.token_ttl: 3600
   └─> auth.token_policies: ["ci-cd-policy"]

5. Request AWS Credentials
   Request:
   ├─> GET /v1/aws/creds/ci-cd-role
   └─> Headers: X-Vault-Token: <vault-token>

   Vault Processing:
   ├─> Check token has permission
   ├─> Check policy allows path
   ├─> Call AWS STS AssumeRole
   └─> Generate temporary credentials

   Response:
   ├─> access_key: "ASIA..."
   ├─> secret_key: "...encrypted..."
   ├─> session_token: "...session..."
   ├─> lease_id: "aws/creds/ci-cd-role/..."
   ├─> lease_duration: 1800 (30 minutes)
   └─> metadata:
       ├─> created_by: vault
       ├─> arn: arn:aws:iam::123456789012:user/vault-...

6. Request Database Credentials
   Request:
   ├─> GET /v1/database/creds/ci-cd-role
   └─> Headers: X-Vault-Token: <vault-token>

   Vault Processing:
   ├─> Check permissions
   ├─> Connect to PostgreSQL
   ├─> CREATE ROLE with random password
   ├─> Set VALID UNTIL expiration
   └─> Grant permissions

   Response:
   ├─> username: "v-github-abc123def456"
   ├─> password: "...random 64 char..."
   ├─> lease_id: "database/creds/ci-cd-role/..."
   ├─> lease_duration: 1800 (30 minutes)
   └─> metadata:
       ├─> connection: postgresql://host:5432/db
       ├─> created_at: timestamp
       └─> expires_at: timestamp

7. Set Environment Variables in Job
   ├─> export AWS_ACCESS_KEY_ID="ASIA..."
   ├─> export AWS_SECRET_ACCESS_KEY="..."
   ├─> export AWS_SESSION_TOKEN="..."
   ├─> export DB_USER="v-github-..."
   ├─> export DB_PASSWORD="..."
   ├─> export DB_HOST="postgres.internal"
   └─> export DB_PORT="5432"

8. Pipeline Execution
   ├─> Build phase
   │   ├─> Docker build (uses AWS ECR login)
   │   ├─> Scan image
   │   └─> Push to ECR
   │
   ├─> Test phase
   │   ├─> Run tests
   │   ├─> Connect to DB (uses temporary user)
   │   └─> Generate coverage
   │
   └─> Deploy phase
       ├─> Configure kubectl
       ├─> Update k8s secrets
       ├─> Deploy app
       └─> Wait for rollout

9. Automatic Expiration
   AWS Credentials:
   ├─> Lease expires after 30m
   ├─> Session token becomes invalid
   └─> Job fails if still running

   Database User:
   ├─> VALID UNTIL constraint triggered
   ├─> User can no longer connect
   └─> Vault revokes after expiration

   Vault Token:
   ├─> TTL expires after 1h
   ├─> Token becomes invalid
   └─> Cannot request new credentials

10. Audit Trail
    Logged in Vault:
    ├─> OIDC authentication attempt
    ├─> Token issued (client_token masked)
    ├─> AWS credentials requested
    ├─> AWS credentials issued (masked)
    ├─> Database credentials requested
    ├─> Database credentials issued (masked)
    ├─> Token revoked (at expiration)
    ├─> AWS credentials revoked (at expiration)
    └─> Database user deleted (at expiration)
```

## Componentes e Responsabilidades

### GitHub Actions
- Triggers workflow baseado em eventos
- Fornece OIDC token automaticamente
- Nunca armazena secrets
- Ambiente isolado por job

### Vault
- Valida OIDC tokens do GitHub
- Emite Vault tokens de curta vida
- Gerencia dynamic credentials
- Mantém audit logs
- Expira automaticamente

### AWS (STS)
- Assume roles através do Vault
- Gera access/secret keys temporários
- Valida credenciais
- Revoga ao expirar

### PostgreSQL
- Armazena roles temporários
- Valida credenciais
- Nega acesso após VALID UNTIL
- Vault deleta roles depois

### Kubernetes
- Executa workloads com secrets
- External Secrets sincroniza do Vault
- Restart pods em rotação
- Valida credenciais em env vars

## Segurança por Camada

### Camada 1: Emissão de Tokens
- ✅ JWT assinado pelo GitHub
- ✅ OIDC discovery valida assinatura
- ✅ Audience matching obrigatório
- ✅ Subject binding por repo

### Camada 2: Autenticação Vault
- ✅ Política JWT-only (sem tokens estáticos)
- ✅ TTL curto (1-5 minutos para OIDC JWT)
- ✅ Nenhuma permissão de renovação cruzada
- ✅ Logs auditam cada acesso

### Camada 3: Credenciais Dinâmicas
- ✅ AWS: Session tokens com expiration
- ✅ Database: Usuários temporários com VALID UNTIL
- ✅ TTL curto (30 minutos default)
- ✅ Revogação imediata ao expirar

### Camada 4: Kubernetes
- ✅ ServiceAccount por namespace
- ✅ RBAC restricto por pod
- ✅ Network policies isolam tráfego
- ✅ Secrets criptografados em etcd

## Escalabilidade

### Horizontal
- Múltiplos Vault nodes com Raft storage
- Load balancer de sessão
- Múltiplos replicas do ESO

### Vertical
- TTL mais curto = menos leases ativos
- Revogação em batch para cleanup
- Compression de audit logs

### Performance
- Caching local de tokens (30s max)
- Batch renewal de credentials
- Async secret sync com ESO
