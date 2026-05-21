# Configuration for Vault server

# Listener configuration
listener "tcp" {
  address       = "0.0.0.0:8200"
  tls_disable   = 1
}

# Storage backend (raft for HA)
storage "raft" {
  path    = "/vault/data"
  node_id = "node1"
}

# UI configuration
ui = true

# API address for client redirect
api_addr = "http://0.0.0.0:8200"

# Cluster address
cluster_addr = "http://0.0.0.0:8201"

# Log level
log_level = "info"

# Default lease duration
default_lease_duration = "3600s"

# Maximum lease duration
max_lease_duration = "86400s"

# Audit logging
audit {
  file {
    path = "/vault/logs/audit.log"
  }
}

# Enable telemetry (optional)
telemetry {
  prometheus_retention_time = "30s"
}
