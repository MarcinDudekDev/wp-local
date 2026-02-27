#!/bin/bash
# Output functions for wp-local

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

error() {
    echo -e "${RED}✗ $1${NC}" >&2
}

success() {
    echo -e "${GREEN}✓ $1${NC}"
}

info() {
    echo -e "${BLUE}→ $1${NC}"
}

warn() {
    echo -e "${YELLOW}⚠ $1${NC}"
}

debug() {
    if [ "${WP_LOCAL_DEBUG:-}" == "1" ]; then
        echo -e "${YELLOW}[DEBUG] $1${NC}" >&2
    fi
}
