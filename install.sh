#!/bin/bash
# wp-local installer
# Checks dependencies and symlinks wp-local to PATH

set -euo pipefail

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

error() { echo -e "${RED}✗ $1${NC}" >&2; }
success() { echo -e "${GREEN}✓ $1${NC}"; }
info() { echo -e "${BLUE}→ $1${NC}"; }
warn() { echo -e "${YELLOW}⚠ $1${NC}"; }

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
INSTALL_DIR="${INSTALL_DIR:-/usr/local/bin}"

echo ""
echo "wp-local installer"
echo "==================="
echo ""

# Check bash version
info "Checking bash version..."
if [ "${BASH_VERSINFO[0]}" -lt 4 ]; then
    error "bash 4+ required (found ${BASH_VERSION})"
    if [ "$(uname -s)" = "Darwin" ]; then
        info "Install with: brew install bash"
    fi
    exit 1
fi
success "bash ${BASH_VERSION}"

# Check required tools
missing=0

for tool in docker jq curl mkcert; do
    if command -v "$tool" &>/dev/null; then
        success "$tool found"
    else
        error "$tool not found"
        case "$tool" in
            docker)
                info "Install Docker Desktop: https://www.docker.com/products/docker-desktop/"
                ;;
            mkcert)
                info "Install with: brew install mkcert && mkcert -install"
                ;;
            jq)
                if [ "$(uname -s)" = "Darwin" ]; then
                    info "Install with: brew install jq"
                else
                    info "Install with: sudo apt install jq"
                fi
                ;;
            curl)
                info "Install with your package manager"
                ;;
        esac
        missing=1
    fi
done

if [ "$missing" -eq 1 ]; then
    echo ""
    error "Missing dependencies - install them and re-run this script"
    exit 1
fi

# Check if Docker is running
info "Checking Docker daemon..."
if docker info &>/dev/null; then
    success "Docker is running"
else
    error "Docker is not running - start Docker Desktop first"
    exit 1
fi

# Check mkcert CA
info "Checking mkcert CA..."
if mkcert -check 2>/dev/null || [ -f "$(mkcert -CAROOT)/rootCA.pem" ] 2>/dev/null; then
    success "mkcert CA installed"
else
    info "Installing mkcert CA (one-time setup)..."
    mkcert -install
    success "mkcert CA installed"
fi

# Symlink to PATH
echo ""
info "Installing wp-local to $INSTALL_DIR..."
chmod +x "$SCRIPT_DIR/wp-local"

if [ -L "$INSTALL_DIR/wp-local" ] || [ -f "$INSTALL_DIR/wp-local" ]; then
    warn "Removing existing $INSTALL_DIR/wp-local"
    sudo rm -f "$INSTALL_DIR/wp-local"
fi

sudo ln -s "$SCRIPT_DIR/wp-local" "$INSTALL_DIR/wp-local"
success "Symlinked wp-local to $INSTALL_DIR/wp-local"

# Create data directory
mkdir -p "$HOME/.wp-local/plugins"
success "Created ~/.wp-local/"

echo ""
success "Installation complete!"
echo ""
info "Quick start:"
info "  wp-local create mysite.test"
info "  wp-local list"
info "  open https://mysite.test"
echo ""
