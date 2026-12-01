#!/bin/bash

# Install KVM Environment
# Support Ubuntu/Debian/CentOS/Rocky/AlmaLinux/RHEL/Kylin/TencentOS/OpenCloudOS/CTyunOS

set -e

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[0;33m'
NC='\033[0m'

OS=""
VERSION=""

detect_os() {
    if [ -f /etc/os-release ]; then
        . /etc/os-release
        OS=$(printf '%s' "$ID" | tr '[:upper:]' '[:lower:]')
        VERSION="$VERSION_ID"

        case "$OS" in
            kylin|kylin-server|openkylin)
                OS="kylin"
                ;;
        esac
    elif [ -f /etc/redhat-release ]; then
        OS="rhel"
        VERSION=$(grep -oE '[0-9]+' /etc/redhat-release | head -1)
    else
        echo -e "${RED}Unsupported operating system.${NC}"
        exit 1
    fi
}

# Keep this helper inline so the installer can run on its own.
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

install_packages() {
    echo -e "${GREEN}Detected system: ${OS} ${VERSION}${NC}"
    echo -e "${GREEN}Installing KVM environment...${NC}"

    case "$OS" in
        ubuntu|debian)
            export DEBIAN_FRONTEND=noninteractive

            apt-get update

            local qemu_package=qemu-kvm
            local virt_suffix=""
            if [[ "$OS" == ubuntu && "$VERSION" == 26.04 ]]; then
                local hwe_status
                if hwe_status=$(dpkg-query -W -f='${db:Status-Status}' ubuntu-virt-hwe 2>/dev/null); then
                    case "$hwe_status" in
                        installed) virt_suffix="-hwe" ;;
                        not-installed|config-files) ;;
                        *)
                            echo "ubuntu-virt-hwe is in state '$hwe_status'. Finish the pending package operation before retrying." >&2
                            return 1
                            ;;
                    esac
                elif [[ $? -ne 1 ]]; then
                    echo "Failed to query the package status of ubuntu-virt-hwe." >&2
                    return 1
                fi
                case "$(dpkg --print-architecture)" in
                    amd64) qemu_package="qemu-system-x86${virt_suffix}" ;;
                    arm64) qemu_package="qemu-system-arm${virt_suffix}" ;;
                esac
            fi

            apt-get install -y \
                "$qemu_package" \
                "qemu-utils${virt_suffix}" \
                "libvirt-daemon-system${virt_suffix}" \
                "libvirt-clients${virt_suffix}" \
                virtinst
            ;;

        centos|rocky|almalinux|rhel|kylin|tencentos|opencloudos|ctyunos)
            if command -v dnf >/dev/null 2>&1; then
                PKG=dnf
            elif command -v yum >/dev/null 2>&1; then
                PKG=yum
            else
                echo -e "${RED}Neither dnf nor yum was found.${NC}"
                exit 1
            fi

            install_rpm_packages "$PKG" \
                qemu-kvm \
                qemu-img \
                libvirt \
                libvirt-client \
                virt-install
            ;;

        *)
            echo -e "${RED}Unsupported system: ${OS}${NC}"
            exit 1
            ;;
    esac
}

start_libvirt() {
    echo -e "${GREEN}Starting libvirt service...${NC}"

    systemctl enable libvirtd >/dev/null 2>&1 || true
    systemctl restart libvirtd
}

check_libvirt() {
    echo -e "${GREEN}Checking libvirt...${NC}"

    if systemctl is-active --quiet libvirtd; then
        echo -e "${GREEN}✓ libvirt is running.${NC}"
    else
        echo -e "${RED}✗ libvirt is not running.${NC}"
        exit 1
    fi
}

print_summary() {
    echo
    echo -e "${GREEN}KVM environment installation completed successfully.${NC}"
    echo
    echo -e "${YELLOW}Installed Components:${NC}"
    echo "  ✓ QEMU/KVM"
    echo "  ✓ libvirt"
    echo "  ✓ qemu-img"
    echo "  ✓ virt-install"
    echo
}

main() {
    detect_os
    install_packages
    start_libvirt
    check_libvirt
    print_summary
}

if [[ -z "${BASH_SOURCE[0]:-}" || "${BASH_SOURCE[0]:-}" == "$0" ]]; then
    main "$@"
fi
