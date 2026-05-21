-- Initialize PostgreSQL for Vault integration
-- Create role for Vault to use

CREATE ROLE ci_cd_role;

-- Create a schema for temporary credentials
CREATE SCHEMA IF NOT EXISTS vault_managed;

-- Grant permissions to vault-managed schema
GRANT USAGE ON SCHEMA vault_managed TO ci_cd_role;
GRANT CREATE ON SCHEMA vault_managed TO ci_cd_role;

-- Create a table to track temporary users
CREATE TABLE IF NOT EXISTS vault_managed.temp_users (
  username TEXT PRIMARY KEY,
  created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
  expires_at TIMESTAMP,
  created_by TEXT DEFAULT 'vault'
);

-- Grant permissions
GRANT ALL PRIVILEGES ON TABLE vault_managed.temp_users TO ci_cd_role;
GRANT USAGE, CREATE ON SCHEMA vault_managed TO ci_cd_role;
