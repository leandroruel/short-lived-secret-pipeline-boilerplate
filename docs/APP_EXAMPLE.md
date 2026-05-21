# Exemplo de aplicação Node.js com suporte a Vault credentials

```javascript
// server.js - Exemplo de aplicação usando short-lived credentials

const express = require('express');
const { Client } = require('pg');
const AWS = require('aws-sdk');

const app = express();

// Configurar AWS SDK com credenciais do Vault
AWS.config.update({
  accessKeyId: process.env.AWS_ACCESS_KEY_ID,
  secretAccessKey: process.env.AWS_SECRET_ACCESS_KEY,
  sessionToken: process.env.AWS_SESSION_TOKEN,
  region: process.env.AWS_REGION || 'us-east-1'
});

const s3 = new AWS.S3();

// Conectar ao PostgreSQL com credenciais do Vault
const pgClient = new Client({
  user: process.env.DB_USER,
  password: process.env.DB_PASSWORD,
  host: process.env.DB_HOST,
  port: process.env.DB_PORT || 5432,
  database: process.env.DB_NAME || 'app'
});

// Health check endpoint
app.get('/health', async (req, res) => {
  try {
    // Verificar DB
    await pgClient.query('SELECT 1');
    
    // Verificar AWS
    await s3.listBuckets().promise();
    
    res.json({
      status: 'healthy',
      db: 'connected',
      aws: 'connected',
      timestamp: new Date().toISOString()
    });
  } catch (error) {
    res.status(503).json({
      status: 'unhealthy',
      error: error.message
    });
  }
});

// Readiness endpoint
app.get('/ready', (req, res) => {
  // Verificar se credenciais foram carregadas
  if (!process.env.DB_USER || !process.env.AWS_ACCESS_KEY_ID) {
    return res.status(503).json({ ready: false });
  }
  
  res.json({ ready: true });
});

// Exemplo endpoint que usa credenciais
app.get('/data', async (req, res) => {
  try {
    // Query database com credenciais temporárias
    const result = await pgClient.query('SELECT * FROM users LIMIT 10');
    
    res.json({
      count: result.rows.length,
      data: result.rows,
      credentials_valid: true
    });
  } catch (error) {
    // Se credenciais expiraram, erro aqui
    res.status(503).json({
      error: 'Credentials expired or database unavailable',
      message: error.message
    });
  }
});

// Conectar ao banco
pgClient.connect();

// Iniciar servidor
const PORT = process.env.PORT || 8080;
app.listen(PORT, () => {
  console.log(`✅ Server running on port ${PORT}`);
  console.log(`📊 Health check: http://localhost:${PORT}/health`);
  console.log(`🔐 Database credentials TTL: ${process.env.DB_TTL || 'unknown'}`);
  console.log(`🔑 AWS credentials TTL: ${process.env.AWS_TTL || 'unknown'}`);
});

// Graceful shutdown
process.on('SIGTERM', async () => {
  console.log('SIGTERM received, shutting down gracefully');
  await pgClient.end();
  process.exit(0);
});
```

## Variáveis de Ambiente Esperadas

A aplicação espera estas variáveis (fornecidas pelo Vault):

```
DB_USER=v-github-abc123def456789      # Usuário temporário PostgreSQL
DB_PASSWORD=...random-64-chars...     # Senha temporária
DB_HOST=postgres.internal             # Host do banco
DB_PORT=5432                          # Porta do banco
DB_NAME=app                           # Nome do database

AWS_ACCESS_KEY_ID=ASIA...            # Access key AWS temporária
AWS_SECRET_ACCESS_KEY=...            # Secret key AWS temporária
AWS_SESSION_TOKEN=...                # Session token AWS
AWS_REGION=us-east-1                 # Região AWS

DB_TTL=1800                          # TTL em segundos (30min)
AWS_TTL=1800                         # TTL em segundos (30min)
```

## Como Funciona

1. **Inicialização**: App lê variáveis de ambiente (fornecidas pelo Vault/Kubernetes)
2. **Conexão**: Conecta ao PostgreSQL com credenciais temporárias
3. **Requisições**: Usa credenciais para acessar recursos
4. **Health Checks**: Validam que credenciais ainda são válidas
5. **Expiração**: Quando TTL expira, credenciais ficam inválidas
6. **Restart**: Kubernetes detecta falha e reinicia com novas credenciais

## Tratamento de Expiração

Quando credentials expiram:

```javascript
// Erro típico
Error: password authentication failed for user "v-github-..."
Error: EAUTH: AWS credentials are not provided

// Solução
// 1. Kubernetes detecta /health falhar
// 2. Restart pod
// 3. External Secrets Operator fornece novas credenciais
// 4. Pod executa novamente
```
