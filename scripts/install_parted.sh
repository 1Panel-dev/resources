#!/bin/bash
# Non-interactive parted installer for the 1Panel script library.
# Installs tools only; does not partition, format, or mount any device.
set -eu

PATH="${PATH:-/usr/bin:/bin}:/usr/local/sbin:/usr/sbin:/sbin"
export PATH

log() {
    printf '[parted] %s\n' "$*"
}

fail() {
    log "ERROR: $*" >&2
    exit 1
}

tools_available() {
    command -v parted >/dev/null 2>&1 && command -v partprobe >/dev/null 2>&1
}

main() {
    [ "$(uname -s)" = Linux ] || fail 'This script supports Linux only.'

    if tools_available; then
        log 'parted and partprobe are already installed.'
        return 0
    fi

    [ "$(id -u)" -eq 0 ] || fail 'Run this script as root.'

    if command -v apt-get >/dev/null 2>&1; then
        log 'Installing parted with apt-get...'
        export DEBIAN_FRONTEND=noninteractive
        apt-get update || fail 'Failed to refresh package indexes.'
        apt-get install -y parted || fail 'Failed to install parted with apt-get.'
    elif command -v dnf >/dev/null 2>&1; then
        log 'Installing parted with dnf...'
        dnf install -y parted || fail 'Failed to install parted with dnf.'
    elif command -v yum >/dev/null 2>&1; then
        log 'Installing parted with yum...'
        yum install -y parted || fail 'Failed to install parted with yum.'
    elif command -v zypper >/dev/null 2>&1; then
        log 'Installing parted with zypper...'
        zypper --non-interactive install parted || fail 'Failed to install parted with zypper.'
    elif command -v apk >/dev/null 2>&1; then
        log 'Installing parted with apk...'
        apk add --no-cache parted || fail 'Failed to install parted with apk.'
    elif command -v pacman >/dev/null 2>&1; then
        log 'Installing parted with pacman...'
        pacman -S --needed --noconfirm parted || fail 'Failed to install parted with pacman.'
    else
        fail 'No supported package manager found (apt-get, dnf, yum, zypper, apk, pacman). Install parted manually.'
    fi

    # Clear cached command paths before checking the installed tools.
    hash -r 2>/dev/null || true
    tools_available || fail 'Installation finished, but parted or partprobe is still unavailable. Check the package installation and PATH.'
    log "parted: $(command -v parted)"
    log "partprobe: $(command -v partprobe)"
    log 'Installation completed successfully.'
}

if [[ -z "${BASH_SOURCE[0]:-}" || "${BASH_SOURCE[0]:-}" == "$0" ]]; then
    main "$@"
fi
