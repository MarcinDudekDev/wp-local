#!/bin/bash
# Configuration management for wp-local

# Ensure wp-local directory exists
ensure_data_dir() {
    mkdir -p "$WP_LOCAL_DIR"
    mkdir -p "$WP_LOCAL_DIR/sites"
    mkdir -p "$WP_LOCAL_DIR/certs"
    mkdir -p "$WP_LOCAL_DIR/plugins"
}

# Ensure MySQL low-memory config exists
ensure_mysql_config() {
    local config_file="$WP_LOCAL_DIR/mysql-low-memory.cnf"
    if [ ! -f "$config_file" ]; then
        cat > "$config_file" << 'CNFEOF'
[mysqld]
# Low memory config for local dev (~150MB instead of ~400MB)
performance_schema = off
innodb_buffer_pool_size = 64M
innodb_log_buffer_size = 4M
key_buffer_size = 8M
table_open_cache = 200
table_definition_cache = 200
max_connections = 20
thread_cache_size = 4
sort_buffer_size = 256K
read_buffer_size = 256K
read_rnd_buffer_size = 256K
join_buffer_size = 256K
tmp_table_size = 16M
max_heap_table_size = 16M
CNFEOF
    fi
}

# Initialize config file if missing
init_config() {
    ensure_data_dir
    if [ ! -f "$CONFIG_FILE" ]; then
        echo '{"sites":{}}' > "$CONFIG_FILE"
    fi
}

# Get site config
get_site_config() {
    local domain="$1"
    init_config
    jq -r --arg domain "$domain" '.sites[$domain] // empty' "$CONFIG_FILE"
}

# Save site config
save_site_config() {
    local domain="$1"
    local config="$2"
    init_config
    local tmp
    tmp=$(mktemp) || return 1
    trap "rm -f '$tmp'" RETURN
    jq --arg domain "$domain" --argjson config "$config" '.sites[$domain] = $config' "$CONFIG_FILE" > "$tmp" && mv "$tmp" "$CONFIG_FILE"
}

# Remove site config
remove_site_config() {
    local domain="$1"
    init_config
    local tmp
    tmp=$(mktemp) || return 1
    trap "rm -f '$tmp'" RETURN
    jq --arg domain "$domain" 'del(.sites[$domain])' "$CONFIG_FILE" > "$tmp" && mv "$tmp" "$CONFIG_FILE"
}

# List all configured sites
list_configured_sites() {
    init_config
    jq -r '.sites | keys[]' "$CONFIG_FILE" 2>/dev/null || true
}

# Get site directory
get_site_dir() {
    local domain="$1"
    echo "$WP_LOCAL_DIR/sites/$domain"
}

# Get normalized site name (for container naming)
# Replaces non-alphanumeric with hyphens, lowercases, collapses consecutive hyphens, strips leading/trailing hyphens
normalize_name() {
    echo "$1" | sed 's/[^a-zA-Z0-9]/-/g' | tr '[:upper:]' '[:lower:]' | sed 's/-\{2,\}/-/g' | sed 's/^-*//;s/-*$//'
}
