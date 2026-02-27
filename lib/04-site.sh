#!/bin/bash
# Site management utilities for wp-local

# Get site URL (with SSL)
get_site_url() {
    local domain="$1"
    echo "https://$domain"
}

# Check if site exists and return its directory
# Returns empty string and exit code 1 if not found
require_site_exists() {
    local domain="$1"
    local site_dir=$(get_site_dir "$domain")

    if [ ! -d "$site_dir" ]; then
        error "Site not found: $domain"
        return 1
    fi
    echo "$site_dir"
}

# Check if site is running
is_site_running() {
    local domain="$1"
    local container=$(get_wp_container "$domain")
    is_container_running "$container"
}

# Get all site domains
get_all_sites() {
    local sites_dir="$WP_LOCAL_DIR/sites"
    if [ -d "$sites_dir" ]; then
        ls -1 "$sites_dir" 2>/dev/null || true
    fi
}

# Add entry to /etc/hosts
add_hosts_entry() {
    local domain="$1"
    # Check for exact match (anchored pattern to avoid substring matches)
    if ! grep -qE "^127\\.0\\.0\\.1[[:space:]]+${domain//./\\.}$" /etc/hosts 2>/dev/null; then
        info "Adding $domain to /etc/hosts (requires sudo)..."
        # Use printf to safely handle special characters
        printf '127.0.0.1 %s\n' "$domain" | sudo tee -a /etc/hosts > /dev/null
    fi
}

# Remove entry from /etc/hosts
remove_hosts_entry() {
    local domain="$1"
    local escaped_domain="${domain//./\\.}"
    if grep -qE "^127\\.0\\.0\\.1[[:space:]]+${escaped_domain}$" /etc/hosts 2>/dev/null; then
        info "Removing $domain from /etc/hosts (requires sudo)..."
        local tmp="/tmp/hosts.wp-local.$$"
        grep -vE "^127\\.0\\.0\\.1[[:space:]]+${escaped_domain}$" /etc/hosts > "$tmp"
        cat "$tmp" | sudo tee /etc/hosts > /dev/null
        rm -f "$tmp"
    fi
}

# Generate nginx vhost.d config for site
generate_vhost_config() {
    local domain="$1"
    local vhost_dir="$WP_LOCAL_DIR/nginx/vhost.d"
    local vhost_file="$vhost_dir/$domain"

    if [ -f "$vhost_file" ]; then
        return 0
    fi

    mkdir -p "$vhost_dir"
    info "Generating nginx vhost config for $domain..."
    cat > "$vhost_file" << 'VHOST'
# WordPress vhost customizations for DOMAIN_PLACEHOLDER
# Include default optimizations
include /etc/nginx/vhost.d/default;

# WordPress-specific
client_max_body_size 256M;

gzip on;
gzip_vary on;
gzip_proxied any;
gzip_comp_level 6;

location = /xmlrpc.php {
    deny all;
    return 403;
}

location ~* wp-config.php {
    deny all;
    return 403;
}

location ~ /\. {
    deny all;
    return 403;
}
VHOST
    sed -i.bak "s/DOMAIN_PLACEHOLDER/$domain/g" "$vhost_file" && rm -f "$vhost_file.bak"
}

# Generate SSL certificate using mkcert (trusted local CA)
generate_ssl_cert() {
    local domain="$1"
    local cert_dir="$WP_LOCAL_DIR/certs"
    mkdir -p "$cert_dir"

    if [ ! -f "$cert_dir/$domain.crt" ]; then
        info "Generating SSL certificate for $domain..."
        if ! (cd "$cert_dir" && mkcert -cert-file "$domain.crt" -key-file "$domain.key" "$domain"); then
            error "Failed to generate SSL certificate for $domain"
            error "Make sure mkcert is installed: brew install mkcert && mkcert -install"
            return 1
        fi
    fi
}
