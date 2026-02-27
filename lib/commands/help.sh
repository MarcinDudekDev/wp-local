#!/bin/bash
# Help command for wp-local

show_help() {
    cat << 'EOF'
wp-local - Local WordPress Development Environment

Usage: wp-local <command> [options]

Site Management:
  create <domain>         Create new WordPress site
  list                    List all wp-local sites
  start <domain>          Start a stopped site
  stop <domain>           Stop a running site
  destroy <domain>        Permanently delete site

Content Migration:
  migrate <domain> <url>  Set up site with AI1WM for migration
  import <domain> <file>  Import .wpress backup file
  clone <src> <dest>      Clone existing site to new domain

Site Access:
  open <domain>           Open site in browser
  shell <domain>          Open bash shell in container
  logs <domain>           Follow WordPress container logs
  wp <domain> <cmd>       Run WP-CLI command

Maintenance:
  upgrade <domain>        Upgrade WordPress core/plugins
  simplify <domain>       Remove bloat (hello dolly, themes)
  simplify --all          Simplify all sites
  cron [domain]           Run WP-Cron (all sites if no domain)
  rename <old> <new>      Rename site domain

MAMP Integration (macOS only):
  mamp status             Check if MAMP is running
  mamp stop               Stop MAMP (frees ports 80/443)
  mamp start              Start MAMP

Examples:
  wp-local create mysite.test
  wp-local migrate client.test https://client-site.com
  wp-local import backup.test ~/Downloads/site-backup.wpress
  wp-local wp mysite.test plugin list
  wp-local clone mysite.test mysite-staging.test

Notes:
  - Sites are accessible at https://<domain>
  - SSL certificates generated via mkcert (locally trusted)
  - Requires Docker, mkcert, jq, curl, and bash 4+
  - Adds entries to /etc/hosts (requires sudo)
  - MAMP must be stopped for wp-local to use ports 80/443 (macOS)

EOF
}
