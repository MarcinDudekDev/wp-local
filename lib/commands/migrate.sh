#!/bin/bash
# Migration commands for wp-local

# Auto-download All-in-One WP Migration from WordPress.org
ensure_aiw_plugin() {
    if [ -f "$AIW_PLUGIN_ZIP" ]; then
        return 0
    fi

    info "Downloading All-in-One WP Migration plugin..."
    mkdir -p "$(dirname "$AIW_PLUGIN_ZIP")"

    # Get download URL from WordPress.org API
    local api_url="https://api.wordpress.org/plugins/info/1.2/?action=plugin_information&slug=all-in-one-wp-migration"
    local download_url
    download_url=$(curl -sS "$api_url" | jq -r '.download_link // empty')

    if [ -z "$download_url" ]; then
        warn "Could not get download URL from WordPress.org API"
        warn "Falling back to direct install via WP-CLI inside container"
        return 1
    fi

    if curl -sS -L -o "$AIW_PLUGIN_ZIP" "$download_url"; then
        success "Downloaded All-in-One WP Migration"
        return 0
    else
        warn "Download failed - will install via WP-CLI instead"
        rm -f "$AIW_PLUGIN_ZIP"
        return 1
    fi
}

migrate_site() {
    local domain="$1"
    local source_url="$2"
    local existing_site=false

    # Parse additional arguments
    shift 2 || true
    while [[ $# -gt 0 ]]; do
        case "$1" in
            --existing)
                existing_site=true
                shift
                ;;
            *)
                shift
                ;;
        esac
    done

    if [ -z "$domain" ] || [ -z "$source_url" ]; then
        error "Please specify domain and source URL"
        info "Usage: wp-local migrate <domain> <source-url> [--existing]"
        info ""
        info "Options:"
        info "  --existing      Use existing local site instead of creating new one"
        exit 1
    fi

    # Create fresh site first (unless --existing)
    if [ "$existing_site" = true ]; then
        require_site_exists "$domain" || exit 1
        info "Using existing site: $domain"
    else
        create_site "$domain"
    fi

    local container=$(get_wp_container "$domain")

    # Install All-in-One WP Migration plugin
    info "Installing migration plugin..."
    ensure_aiw_plugin
    if [ -f "$AIW_PLUGIN_ZIP" ]; then
        docker cp "$AIW_PLUGIN_ZIP" "$container:/tmp/aiw.zip"
        docker exec "$container" wp plugin install /tmp/aiw.zip --activate --allow-root
    else
        docker exec "$container" wp plugin install all-in-one-wp-migration --activate --allow-root
    fi

    success "Site ready for migration"
    info "Next steps:"
    info "  1. Export backup from $source_url using All-in-One WP Migration"
    info "  2. Import backup at $(get_site_url "$domain")/wp-admin/admin.php?page=ai1wm_import"
}

import_wpress() {
    local domain="$1"
    local wpress_file="$2"

    if [ -z "$domain" ]; then
        error "Please specify a domain"
        info "Usage: wp-local import <domain> <wpress-file>"
        exit 1
    fi

    if [ -z "$wpress_file" ]; then
        error "Please specify a .wpress file"
        info "Usage: wp-local import <domain> <wpress-file>"
        exit 1
    fi

    if [ ! -f "$wpress_file" ]; then
        error "File not found: $wpress_file"
        exit 1
    fi

    local site_dir=$(get_site_dir "$domain")
    local container=$(get_wp_container "$domain")

    # Create site if it doesn't exist
    if [ ! -d "$site_dir" ]; then
        create_site "$domain"
    fi

    # Ensure site is running
    if ! is_container_running "$container"; then
        start_site "$domain"
    fi

    # Install AI1WM if not installed
    info "Ensuring migration plugin is installed..."
    ensure_aiw_plugin
    if [ -f "$AIW_PLUGIN_ZIP" ]; then
        docker cp "$AIW_PLUGIN_ZIP" "$container:/tmp/aiw.zip"
        docker exec "$container" wp plugin install /tmp/aiw.zip --activate --allow-root 2>/dev/null || true
    fi

    # Copy wpress file to container
    info "Copying backup file..."
    docker exec "$container" mkdir -p /var/www/html/wp-content/ai1wm-backups
    docker cp "$wpress_file" "$container:/var/www/html/wp-content/ai1wm-backups/"

    success "Backup file copied to site"
    info "Import at: $(get_site_url "$domain")/wp-admin/admin.php?page=ai1wm_import"
}

clone_site() {
    local source="$1"
    local dest="$2"

    if [ -z "$source" ] || [ -z "$dest" ]; then
        error "Please specify source and destination domains"
        info "Usage: wp-local clone <source-domain> <dest-domain>"
        exit 1
    fi

    local source_dir
    source_dir=$(require_site_exists "$source") || exit 1
    local dest_dir=$(get_site_dir "$dest")

    if [ -d "$dest_dir" ]; then
        error "Destination site already exists: $dest"
        exit 1
    fi

    local source_container=$(get_wp_container "$source")

    # Verify source site is running
    if ! is_container_running "$source_container"; then
        error "Source site is not running: $source"
        info "Start it first with: wp-local start $source"
        exit 1
    fi

    info "Cloning $source to $dest..."

    # Use unique temp file to avoid collision
    local tmp_db=$(mktemp "/tmp/wp-clone-XXXXXX.sql")
    trap "rm -f '$tmp_db'" EXIT

    # Export database from source first
    info "Exporting database from source..."
    if ! docker exec "$source_container" wp db export /tmp/db-export.sql --allow-root; then
        error "Failed to export database from source"
        exit 1
    fi

    if ! docker cp "$source_container:/tmp/db-export.sql" "$tmp_db"; then
        error "Failed to copy database export"
        exit 1
    fi

    # Create destination site
    create_site "$dest"

    local dest_container=$(get_wp_container "$dest")

    # Stop destination to copy files safely
    info "Stopping destination for file sync..."
    cd "$dest_dir"
    docker compose stop wordpress

    # Copy wordpress directory (contains wp-content)
    info "Copying WordPress files..."
    rsync -a --delete "$source_dir/wordpress/" "$dest_dir/wordpress/"

    # Restart destination
    docker compose start wordpress
    sleep 3

    # Import database
    info "Importing database..."
    if ! docker cp "$tmp_db" "$dest_container:/tmp/db-import.sql"; then
        error "Failed to copy database to destination"
        exit 1
    fi

    if ! docker exec "$dest_container" wp db import /tmp/db-import.sql --allow-root; then
        error "Failed to import database"
        exit 1
    fi

    # Search and replace URLs
    info "Updating URLs..."
    docker exec "$dest_container" wp search-replace "https://$source" "https://$dest" --allow-root
    docker exec "$dest_container" wp search-replace "http://$source" "https://$dest" --allow-root

    # Clean up container temp files
    docker exec "$source_container" rm -f /tmp/db-export.sql 2>/dev/null || true
    docker exec "$dest_container" rm -f /tmp/db-import.sql 2>/dev/null || true

    success "Site cloned: $(get_site_url "$dest")"
}
