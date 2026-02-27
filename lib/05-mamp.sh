#!/bin/bash
# MAMP integration for wp-local (macOS only)

# Skip MAMP functions entirely on non-macOS
if [ "$(uname -s)" != "Darwin" ]; then
    detect_mamp() { echo "stopped"; }
    stop_mamp() { :; }
    start_mamp() { info "MAMP is macOS-only"; }
    check_port_conflicts() {
        local port="$1"
        if lsof -i ":$port" > /dev/null 2>&1; then
            local process=$(lsof -i ":$port" | tail -1 | awk '{print $1}')
            warn "Port $port in use by: $process"
            return 1
        fi
        return 0
    }
    return 0
fi

MAMP_APP="/Applications/MAMP/MAMP.app"
MAMP_APACHE="/Applications/MAMP/Library/bin/httpd"

# Detect if MAMP is running (returns via stdout, always exits 0)
detect_mamp() {
    if lsof -i :80 2>/dev/null | grep -q httpd; then
        if pgrep -f "MAMP" > /dev/null 2>&1; then
            echo "running"
            return 0
        fi
    fi
    echo "stopped"
    return 0
}

# Stop MAMP
stop_mamp() {
    if [ "$(detect_mamp)" == "running" ]; then
        info "Stopping MAMP..."
        if [ -d "$MAMP_APP" ]; then
            osascript -e 'tell application "MAMP" to stop servers' 2>/dev/null || true
            sleep 2
        fi
        # Force kill if still running
        sudo pkill -f "MAMP" 2>/dev/null || true
        sudo pkill -f "$MAMP_APACHE" 2>/dev/null || true
        sleep 1
        success "MAMP stopped"
    else
        info "MAMP is not running"
    fi
}

# Start MAMP
start_mamp() {
    if [ "$(detect_mamp)" == "stopped" ]; then
        info "Starting MAMP..."
        if [ -d "$MAMP_APP" ]; then
            open "$MAMP_APP"
            sleep 3
            osascript -e 'tell application "MAMP" to start servers' 2>/dev/null || true
            success "MAMP started"
        else
            error "MAMP not found at $MAMP_APP"
            return 1
        fi
    else
        info "MAMP is already running"
    fi
}

# Check for port conflicts
check_port_conflicts() {
    local port="$1"
    if lsof -i ":$port" > /dev/null 2>&1; then
        local process=$(lsof -i ":$port" | tail -1 | awk '{print $1}')
        warn "Port $port in use by: $process"
        return 1
    fi
    return 0
}
