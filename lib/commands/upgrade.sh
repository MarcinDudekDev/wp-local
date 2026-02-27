#!/bin/bash
# Upgrade and maintenance commands for wp-local

upgrade_site() {
    local domain="$1"

    if [ -z "$domain" ]; then
        error "Please specify a domain"
        info "Usage: wp-local upgrade <domain>"
        exit 1
    fi

    # Verify site exists
    require_site_exists "$domain" > /dev/null || exit 1

    local container=$(get_wp_container "$domain")

    if ! is_container_running "$container"; then
        error "Site not running: $domain"
        exit 1
    fi

    info "Upgrading $domain..."

    # Update WordPress core
    info "Updating WordPress core..."
    docker exec "$container" wp core update --allow-root

    # Update plugins
    info "Updating plugins..."
    docker exec "$container" wp plugin update --all --allow-root

    # Update themes
    info "Updating themes..."
    docker exec "$container" wp theme update --all --allow-root

    # Clear cache
    docker exec "$container" wp cache flush --allow-root 2>/dev/null || true

    success "Site upgraded: $domain"
}

simplify_site() {
    local domain="$1"

    if [ -z "$domain" ]; then
        error "Please specify a domain"
        info "Usage: wp-local simplify <domain>"
        exit 1
    fi

    # Verify site exists
    require_site_exists "$domain" > /dev/null || exit 1

    local container=$(get_wp_container "$domain")

    if ! is_container_running "$container"; then
        error "Site not running: $domain"
        exit 1
    fi

    info "Simplifying $domain..."

    # Remove default plugins
    docker exec "$container" wp plugin delete hello --allow-root 2>/dev/null || true
    docker exec "$container" wp plugin delete akismet --allow-root 2>/dev/null || true

    # Remove unused themes (keep only active)
    local -a inactive_themes
    mapfile -t inactive_themes < <(docker exec "$container" wp theme list --status=inactive --field=name --allow-root 2>/dev/null)
    if [ ${#inactive_themes[@]} -gt 0 ]; then
        docker exec "$container" wp theme delete "${inactive_themes[@]}" --allow-root 2>/dev/null || true
    fi

    # Remove sample content
    docker exec "$container" wp post delete 1 2 --force --allow-root 2>/dev/null || true
    docker exec "$container" wp comment delete 1 --force --allow-root 2>/dev/null || true

    success "Site simplified: $domain"
}

simplify_all() {
    local -a sites
    mapfile -t sites < <(get_all_sites)

    if [ ${#sites[@]} -eq 0 ]; then
        info "No sites found"
        return
    fi

    for domain in "${sites[@]}"; do
        [ -z "$domain" ] && continue
        local container=$(get_wp_container "$domain")
        if is_container_running "$container"; then
            simplify_site "$domain"
        else
            warn "Skipping $domain (not running)"
        fi
    done
}
