#!/bin/bash

# Install Fail2ban
# Support Ubuntu/Debian/CentOS/RHEL/Almalinux/Alpine/Arch Linux

set -e

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[0;33m'
NC='\033[0m' # No Color


detect_os() {
    if [ -f /etc/os-release ]; then
        . /etc/os-release
        OS=$(printf '%s' "$ID" | tr '[:upper:]' '[:lower:]')
        VERSION=$VERSION_ID
    elif type lsb_release >/dev/null 2>&1; then
        OS=$(lsb_release -si | tr '[:upper:]' '[:lower:]')
        VERSION=$(lsb_release -sr)
    elif [ -f /etc/redhat-release ]; then
        OS="rhel"
        VERSION=$(grep -oE '[0-9]+\.[0-9]+' /etc/redhat-release)
    elif [ -f /etc/alpine-release ]; then
        OS="alpine"
        VERSION=$(cat /etc/alpine-release)
    else
        OS=$(uname -s | tr '[:upper:]' '[:lower:]')
        VERSION=$(uname -r)
    fi
}

# Kept inline: the script library executes each installer independently.
missing_rpm_package() {
    grep -Eq 'No match for argument:|No package .* available\.|Unable to find a match:|No matching Packages to list'
}

report_missing_package() {
    printf 'Package unavailable on %s %s: %s\n' "$OS" "$VERSION" "$*" >&2
    printf 'Please install the software manually from source. This script does not build from source.\n' >&2
}

install_rpm_packages() {
    local manager="$1" install_log status
    shift
    install_log=$(mktemp)
    # Retain live output and the failing exit status, including when tee succeeds.
    if (set -o pipefail; LC_ALL=C "$manager" install -y "$@" 2>&1 | tee "$install_log"); then
        rm -f "$install_log"
        return 0
    else
        status=$?
    fi
    if missing_rpm_package < "$install_log"; then
        report_missing_package "$@"
    else
        printf 'Package installation failed. Check the package-manager output above for repository, network or dependency errors.\n' >&2
    fi
    rm -f "$install_log"
    return "$status"
}

prepare_rpm() {
    PKG=$(command -v dnf || command -v yum || true)
    if [ -z "$PKG" ]; then
        echo "Neither dnf nor yum was found." >&2
        return 1
    fi
}

prepare_extra_repo() {
    local major="${VERSION%%.*}"
    case "$OS" in
        tencentos)
            case "$major" in
                2|3) "$PKG" install -y epel-release ;;
                *) "$PKG" install -y epol-release ;;
            esac
            ;;
        opencloudos)
            case "$major" in
                7|8) "$PKG" install -y epel-release ;;
                *) "$PKG" install -y epol-release ;;
            esac
            ;;
        centos|rhel|rocky|almalinux)
            # EPEL dependencies on EL 8/9 are supplied by PowerTools/CRB.
            if [ "$OS" = almalinux ] || [ "$OS" = rocky ]; then
                "$PKG" install -y dnf-plugins-core
                if [ "$major" = 8 ]; then
                    "$PKG" config-manager --set-enabled powertools
                else
                    "$PKG" config-manager --set-enabled crb
                fi
            fi
            "$PKG" install -y epel-release
            ;;
        # Fedora and CTyunOS use their own configured repositories.
        # CTyunOS version numbers are not Enterprise Linux release numbers.
        fedora|ctyunos) ;;
    esac
}

install_fail2ban() {
    echo -e "${GREEN}Detected system: $OS $VERSION${NC}"

    case "$OS" in
        ubuntu|debian)
            apt-get update
            if ! command -v rsyslogd >/dev/null 2>&1; then
                echo -e "${YELLOW}rsyslog not installed. installing rsyslog...${NC}"
                apt-get install -y rsyslog
            else
                echo -e "${GREEN}rsyslog is already installed.${NC}"
            fi
            apt-get install -y fail2ban
            ;;
        centos|rhel|fedora|rocky|almalinux|tencentos|opencloudos|ctyunos)
            prepare_rpm
            prepare_extra_repo
            install_rpm_packages "$PKG" fail2ban
            ;;
        alpine)
            apk add --no-cache fail2ban
            ;;
        arch)
            pacman -Sy --noconfirm fail2ban
            ;;
        *)
            echo -e "${RED}Unsupported system${NC}"
            exit 1
            ;;
    esac
}

configure_fail2ban() {
    echo -e "${GREEN}Configure Fail2ban...${NC}"
    
    local FAIL2BAN_CONF="/etc/fail2ban/jail.local"
    if [ -e "$FAIL2BAN_CONF" ] || [ -L "$FAIL2BAN_CONF" ]; then
        echo "Keeping existing $FAIL2BAN_CONF"
        return 0
    fi
    local LOG_FILE BAN_ACTION nft_tables
    local nft_action="/etc/fail2ban/action.d/nftables.conf"

    if systemctl is-active --quiet firewalld 2>/dev/null; then
        BAN_ACTION="firewallcmd-ipset"
    elif systemctl is-active --quiet ufw 2>/dev/null || LC_ALL=C ufw status 2>/dev/null | grep -q '^Status: active'; then
        BAN_ACTION="ufw"
    elif [ -f "$nft_action" ] && [ -s "$nft_action" ] && nft_tables=$(nft list tables 2>/dev/null) &&
        { ! command -v iptables >/dev/null 2>&1 || grep -Eq '^table ((ip|ip6) nft_1panel_filter|inet onepanel)$' <<< "$nft_tables"; }; then
        BAN_ACTION="nftables[type=allports]"
    elif command -v iptables >/dev/null 2>&1; then
        BAN_ACTION="iptables-allports"
    else
        echo "No usable firewall found for Fail2ban." >&2
        return 1
    fi

    if [ -f /var/log/secure ]; then
        LOG_FILE="/var/log/secure"
    else
        LOG_FILE="/var/log/auth.log"
        [ -f "$LOG_FILE" ] || touch "$LOG_FILE"
    fi

    cat <<EOF > "$FAIL2BAN_CONF"
#DEFAULT-START
[DEFAULT]
bantime = 600
findtime = 300
maxretry = 5
banaction = $BAN_ACTION
action = %(action_mwl)s
#DEFAULT-END

[sshd]
ignoreip = 127.0.0.1/8
enabled = true
filter = sshd
port = 22
maxretry = 5
findtime = 300
bantime = 600
banaction = $BAN_ACTION
action = %(action_mwl)s
logpath = $LOG_FILE
EOF
}

start_service() {
    echo -e "${GREEN}Start Fail2ban...${NC}"
    
    case "$OS" in
        ubuntu|debian)
            systemctl enable fail2ban
            systemctl restart fail2ban
            ;;
        centos|rhel|fedora|rocky|almalinux|tencentos|opencloudos|ctyunos)
            systemctl enable fail2ban
            systemctl restart fail2ban
            ;;
        alpine)
            rc-update add fail2ban
            rc-service fail2ban start
            ;;
        arch)
            systemctl enable fail2ban
            systemctl restart fail2ban
            ;;
        *)
            echo -e "${YELLOW}The service cannot be started automatically. Please start manually!${NC}"
            ;;
    esac

    if command -v systemctl &> /dev/null; then
        systemctl status fail2ban || true
    else
        rc-service fail2ban status || true
    fi

    echo -e "${GREEN}Fail2ban is installed and started${NC}"
}

main() {
    detect_os
    install_fail2ban
    configure_fail2ban
    start_service
}

if [[ -z "${BASH_SOURCE[0]:-}" || "${BASH_SOURCE[0]:-}" == "$0" ]]; then
    main "$@"
fi
