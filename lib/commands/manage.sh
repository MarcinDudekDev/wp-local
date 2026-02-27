#!/bin/bash
# Site management commands for wp-local

list_sites() {
    local sites_dir="$WP_LOCAL_DIR/sites"

    if [ ! -d "$sites_dir" ] || [ -z "$(ls -A "$sites_dir" 2>/dev/null)" ]; then
        info "No wp-local sites found"
        return
    fi

    echo ""
    printf "%-30s %-10s %-40s\n" "DOMAIN" "STATUS" "URL"
    printf "%-30s %-10s %-40s\n" "------" "------" "---"

    while IFS= read -r domain; do
        [ -z "$domain" ] && continue
        local container=$(get_wp_container "$domain")
        local status="stopped"
        local url="-"

        if is_container_running "$container"; then
            status="running"
            url=$(get_site_url "$domain")
        fi

        printf "%-30s %-10s %-40s\n" "$domain" "$status" "$url"
    done < <(ls -1 "$sites_dir" 2>/dev/null)
    echo ""
}

start_site() {
    local domain="$1"

    if [ -z "$domain" ]; then
        error "Please specify a domain"
        info "Usage: wp-local start <domain>"
        exit 1
    fi

    local site_dir
    site_dir=$(require_site_exists "$domain") || exit 1
    local container=$(get_wp_container "$domain")

    if is_container_running "$container"; then
        info "Site already running: $domain"
        return
    fi

    # Check for MAMP conflicts
    if [ "$(detect_mamp)" == "running" ]; then
        warn "MAMP is running - stopping to free ports..."
        stop_mamp
    fi

    # Ensure proxy is running
    ensure_proxy

    info "Starting $domain..."
    cd "$site_dir"
    docker compose up -d

    if wait_for_container "$container" 60; then
        success "Site started: $(get_site_url "$domain")"
    else
        warn "Containers started but WordPress may still be initializing"
    fi
}

stop_site() {
    local domain="$1"

    if [ -z "$domain" ]; then
        error "Please specify a domain"
        info "Usage: wp-local stop <domain>"
        exit 1
    fi

    local site_dir
    site_dir=$(require_site_exists "$domain") || exit 1

    info "Stopping $domain..."
    cd "$site_dir"
    docker compose down

    success "Site stopped: $domain"
}

destroy_site() {
    local domain="$1"

    if [ -z "$domain" ]; then
        error "Please specify a domain"
        info "Usage: wp-local destroy <domain>"
        exit 1
    fi

    local site_dir
    site_dir=$(require_site_exists "$domain") || exit 1

    # Confirm destruction
    read -p "Destroy $domain and all its data? [y/N] " confirm
    if [ "$confirm" != "y" ] && [ "$confirm" != "Y" ]; then
        info "Cancelled"
        exit 0
    fi

    info "Destroying $domain..."

    # Stop containers and remove volumes
    cd "$site_dir"
    docker compose down -v 2>/dev/null || true

    # Remove site directory (with path validation)
    if [[ "$site_dir" == "$WP_LOCAL_DIR/sites/"* ]] && [ -n "$domain" ]; then
        rm -rf "$site_dir"
    else
        error "Refusing to delete: path validation failed for $site_dir"
        return 1
    fi

    # Remove hosts entry
    remove_hosts_entry "$domain"

    # Remove config
    remove_site_config "$domain"

    # Remove SSL cert
    rm -f "$WP_LOCAL_DIR/certs/$domain.crt" "$WP_LOCAL_DIR/certs/$domain.key"

    # Remove nginx vhost config
    rm -f "$WP_LOCAL_DIR/nginx/vhost.d/$domain"

    success "Site destroyed: $domain"
}
