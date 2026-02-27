#!/bin/bash
# Rename command for wp-local

rename_site() {
    local old_domain="$1"
    local new_domain="$2"

    if [ -z "$old_domain" ] || [ -z "$new_domain" ]; then
        error "Please specify old and new domain"
        info "Usage: wp-local rename <old-domain> <new-domain>"
        exit 1
    fi

    local old_dir
    old_dir=$(require_site_exists "$old_domain") || exit 1
    local new_dir=$(get_site_dir "$new_domain")

    if [ -d "$new_dir" ]; then
        error "Destination site already exists: $new_domain"
        exit 1
    fi

    info "Renaming $old_domain to $new_domain..."

    # Stop the site
    cd "$old_dir"
    docker compose down

    # Generate new SSL cert
    if ! generate_ssl_cert "$new_domain"; then
        error "Failed to generate SSL cert for $new_domain"
        info "Restarting original site..."
        docker compose up -d
        exit 1
    fi

    # Add new hosts entry
    add_hosts_entry "$new_domain"

    # Rename directory (with rollback on failure)
    if ! mv "$old_dir" "$new_dir"; then
        error "Failed to rename site directory"
        info "Rolling back - removing new hosts entry and SSL cert..."
        remove_hosts_entry "$new_domain"
        rm -f "$WP_LOCAL_DIR/certs/$new_domain.crt" "$WP_LOCAL_DIR/certs/$new_domain.key"
        info "Restarting original site..."
        docker compose up -d
        exit 1
    fi

    # Update docker-compose.yml
    local old_name=$(normalize_name "$old_domain")
    local new_name=$(normalize_name "$new_domain")

    # Escape regex metacharacters in domain names for sed
    local old_domain_escaped="${old_domain//./\\.}"
    local old_name_escaped="${old_name//./\\.}"

    sed -i.bak \
        -e "s/wp-${old_name_escaped}/wp-$new_name/g" \
        -e "s/db-${old_name_escaped}/db-$new_name/g" \
        -e "s/VIRTUAL_HOST: ${old_domain_escaped}/VIRTUAL_HOST: $new_domain/g" \
        -e "s/CERT_NAME: ${old_domain_escaped}/CERT_NAME: $new_domain/g" \
        -e "s/WP_REDIS_PREFIX: ${old_name_escaped}_/WP_REDIS_PREFIX: ${new_name}_/g" \
        "$new_dir/docker-compose.yml"
    rm -f "$new_dir/docker-compose.yml.bak"

    # Start site with new name
    cd "$new_dir"
    docker compose up -d

    # Wait for container
    local container=$(get_wp_container "$new_domain")
    wait_for_container "$container" 60

    # Update WordPress URLs
    info "Updating WordPress URLs..."
    docker exec "$container" wp search-replace "https://$old_domain" "https://$new_domain" --allow-root
    docker exec "$container" wp search-replace "http://$old_domain" "https://$new_domain" --allow-root
    docker exec "$container" wp option update siteurl "https://$new_domain" --allow-root
    docker exec "$container" wp option update home "https://$new_domain" --allow-root

    # Remove old hosts entry
    remove_hosts_entry "$old_domain"

    # Update config
    remove_site_config "$old_domain"
    save_site_config "$new_domain" "{\"renamed_from\": \"$old_domain\", \"renamed_at\": \"$(date -Iseconds)\"}"

    # Remove old SSL cert
    rm -f "$WP_LOCAL_DIR/certs/$old_domain.crt" "$WP_LOCAL_DIR/certs/$old_domain.key"

    success "Site renamed: $(get_site_url "$new_domain")"
}
