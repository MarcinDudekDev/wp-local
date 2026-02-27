#!/bin/bash
# Docker utilities for wp-local

# Get WordPress container name for a domain
get_wp_container() {
    local domain="$1"
    local name=$(normalize_name "$domain")
    echo "wp-$name"
}

# Get database container name for a domain
get_db_container() {
    local domain="$1"
    local name=$(normalize_name "$domain")
    echo "db-$name"
}

# Check if container is running
is_container_running() {
    local container="$1"
    docker ps --format '{{.Names}}' | grep -q "^${container}$"
}

# Check if container exists (running or stopped)
container_exists() {
    local container="$1"
    docker ps -a --format '{{.Names}}' | grep -q "^${container}$"
}

# Wait for container to be healthy
wait_for_container() {
    local container="$1"
    local timeout="${2:-60}"
    local elapsed=0

    while [ $elapsed -lt $timeout ]; do
        if docker exec "$container" wp core is-installed --allow-root 2>/dev/null; then
            return 0
        fi
        sleep 2
        elapsed=$((elapsed + 2))
    done
    return 1
}

# Ensure proxy network exists
ensure_proxy_network() {
    if ! docker network inspect wp-local-network >/dev/null 2>&1; then
        info "Creating wp-local-network..."
        docker network create wp-local-network
    fi
}

# Ensure proxy container is running
ensure_proxy() {
    ensure_proxy_network

    if ! is_container_running "$PROXY_NAME"; then
        # If container exists but is stopped, remove it first
        if container_exists "$PROXY_NAME"; then
            info "Removing stopped proxy container..."
            docker rm "$PROXY_NAME" > /dev/null 2>&1 || true
        fi

        info "Starting proxy container..."
        if ! docker run -d \
            --name "$PROXY_NAME" \
            --restart unless-stopped \
            --network wp-local-network \
            -p 80:80 -p 443:443 \
            -v /var/run/docker.sock:/tmp/docker.sock:ro \
            -v "$WP_LOCAL_DIR/certs:/etc/nginx/certs" \
            jwilder/nginx-proxy; then
            error "Failed to start proxy container"
            return 1
        fi
        sleep 2
    fi
}

# Get proxy network name
get_proxy_network() {
    echo "wp-local-network"
}
