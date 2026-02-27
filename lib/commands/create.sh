#!/bin/bash
# Create command for wp-local

create_site() {
    local domain="$1"

    if [ -z "$domain" ]; then
        error "Please specify a domain"
        info "Usage: wp-local create <domain>"
        exit 1
    fi

    local site_dir=$(get_site_dir "$domain")
    local name=$(normalize_name "$domain")

    if [ -d "$site_dir" ]; then
        error "Site already exists: $domain"
        exit 1
    fi

    info "Creating WordPress site: $domain"

    # Check for MAMP conflicts
    if [ "$(detect_mamp)" == "running" ]; then
        warn "MAMP is running - stopping to free ports 80/443..."
        stop_mamp
    fi

    # Create site directory
    mkdir -p "$site_dir"

    # Ensure shared configs exist
    ensure_mysql_config

    # Generate SSL certificate
    generate_ssl_cert "$domain"

    # Generate nginx vhost config
    generate_vhost_config "$domain"

    # Add hosts entry
    add_hosts_entry "$domain"

    # Create docker-compose.yml
    cat > "$site_dir/docker-compose.yml" << YAML
services:
  wordpress:
    image: wordpress:latest
    container_name: wp-$name
    extra_hosts:
      - "host.docker.internal:host-gateway"
    environment:
      WORDPRESS_DB_HOST: db
      WORDPRESS_DB_USER: wordpress
      WORDPRESS_DB_PASSWORD: wordpress
      WORDPRESS_DB_NAME: wordpress
      VIRTUAL_HOST: $domain
      VIRTUAL_PORT: 80
      CERT_NAME: $domain
    volumes:
      - ./wordpress:/var/www/html
      - ./uploads.ini:/usr/local/etc/php/conf.d/uploads.ini
    depends_on:
      - db
    networks:
      - proxy
      - internal

  db:
    image: mysql:8.0
    container_name: db-$name
    environment:
      MYSQL_ROOT_PASSWORD: rootpass
      MYSQL_DATABASE: wordpress
      MYSQL_USER: wordpress
      MYSQL_PASSWORD: wordpress
    volumes:
      - ./mysql:/var/lib/mysql
      - "${WP_LOCAL_DIR}/mysql-low-memory.cnf:/etc/mysql/conf.d/low-memory.cnf:ro"
    networks:
      - internal

networks:
  proxy:
    external: true
    name: wp-local-network
  internal:
    driver: bridge
YAML

    # Create PHP uploads config
    cat > "$site_dir/uploads.ini" << INI
upload_max_filesize = 512M
post_max_size = 512M
memory_limit = 512M
max_execution_time = 600
max_input_time = 600
INI

    # Ensure proxy is running
    ensure_proxy

    # Start the site
    cd "$site_dir"
    docker compose up -d

    # Wait for WordPress to be ready
    info "Waiting for WordPress to initialize..."
    local container=$(get_wp_container "$domain")
    if wait_for_container "$container" 90; then
        success "Site created: $(get_site_url "$domain")"
        info "Admin: $(get_site_url "$domain")/wp-admin"
    else
        warn "Site started but WordPress may still be initializing"
        info "URL: $(get_site_url "$domain")"
    fi

    # Save config
    save_site_config "$domain" "{\"created\": \"$(date -Iseconds)\"}"
}
