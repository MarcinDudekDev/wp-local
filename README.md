# wp-local

Local WordPress development with Docker. One command, SSL included.

## What it does

- Spins up isolated WordPress sites with SSL (mkcert) and `.test` domains
- Each site gets its own MySQL + WordPress containers, routed through nginx-proxy
- Clone existing sites or migrate from production via All-in-One WP Migration
- WP-CLI, shell access, log tailing -- all the stuff you actually need

## Requirements

- Docker
- bash 4+
- [mkcert](https://github.com/FiloSottili/mkcert) (local SSL certs)
- jq
- curl

## Quick Start

```bash
git clone https://github.com/MarcinDudekDev/wp-local.git
cd wp-local
./install.sh
```

The installer checks dependencies, creates `~/.wp-local/`, and symlinks `wp-local` to `/usr/local/bin`.

Create your first site:

```bash
wp-local create mysite.test
```

That's it. Opens at `https://mysite.test` with a fresh WordPress install.

## Commands

### Site lifecycle

| Command | Description |
|---------|-------------|
| `create <domain>` | Create a new WordPress site |
| `list` | Show all sites and their status |
| `start <domain>` | Start a stopped site |
| `stop <domain>` | Stop a running site |
| `destroy <domain>` | Remove site, containers, and data |
| `rename <old> <new>` | Change a site's domain |

### Content

| Command | Description |
|---------|-------------|
| `clone <source> <dest>` | Duplicate an existing local site |
| `migrate <domain> <url>` | Set up site with All-in-One WP Migration |
| `import <domain> <file>` | Import a `.wpress` backup file |

### Access

| Command | Description |
|---------|-------------|
| `open <domain>` | Open site in browser |
| `shell <domain>` | Shell into the WordPress container |
| `logs <domain>` | Tail container logs |
| `wp <domain> <cmd>` | Run WP-CLI commands |

### Maintenance

| Command | Description |
|---------|-------------|
| `upgrade <domain>` | Update WordPress core, plugins, themes |
| `simplify <domain>` | Strip default themes/plugins to essentials |
| `cron [domain]` | Trigger WP-Cron (all sites if no domain) |

### macOS / MAMP

| Command | Description |
|---------|-------------|
| `mamp status` | Check if MAMP is hogging port 80/443 |
| `mamp stop` | Stop MAMP services |
| `mamp start` | Restart MAMP services |

## How it works

Each site runs as a pair of Docker containers: WordPress (Apache + PHP) and MySQL. A shared nginx-proxy container listens on ports 80 and 443, routing requests to the right site by hostname. SSL certs are generated per-domain using mkcert and trusted by your system keychain. The script adds `/etc/hosts` entries so `.test` domains resolve to `127.0.0.1`. MySQL runs with a low-memory config (~150MB instead of the default ~400MB) so you can run several sites without your laptop catching fire.

All site data lives in `~/.wp-local/` -- Docker volumes, certs, config, and cached plugins.

## License

MIT
