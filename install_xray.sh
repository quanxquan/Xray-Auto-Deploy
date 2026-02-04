#!/bin/bash

set -e

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[0;33m'
BLUE='\033[0;34m'
CYAN='\033[0;36m'
NC='\033[0m'

XRAY_CONFIG_DIR="/usr/local/etc/xray"
XRAY_CONFIG_FILE="${XRAY_CONFIG_DIR}/config.json"
XRAY_BIN_DIR="/usr/local/bin"
XRAY_LOG_DIR="/var/log/xray"
XRAY_SERVICE_FILE="/etc/systemd/system/xray.service"

PORT=443
SNI="www.microsoft.com"

print_info() {
    echo -e "${BLUE}[INFO]${NC} $1"
}

print_success() {
    echo -e "${GREEN}[SUCCESS]${NC} $1"
}

print_warning() {
    echo -e "${YELLOW}[WARNING]${NC} $1"
}

print_error() {
    echo -e "${RED}[ERROR]${NC} $1"
}

check_root() {
    if [[ $EUID -ne 0 ]]; then
        print_error "This script must be run as root"
        exit 1
    fi
}

check_system() {
    if [[ -f /etc/os-release ]]; then
        source /etc/os-release
        OS=$ID
    else
        print_error "Cannot determine OS type"
        exit 1
    fi
    
    case $OS in
        ubuntu|debian)
            PKG_MANAGER="apt"
            PKG_UPDATE="apt update -y"
            PKG_INSTALL="apt install -y"
            ;;
        centos|rhel|fedora|rocky|almalinux)
            PKG_MANAGER="yum"
            PKG_UPDATE="yum update -y"
            PKG_INSTALL="yum install -y"
            if command -v dnf &> /dev/null; then
                PKG_MANAGER="dnf"
                PKG_UPDATE="dnf update -y"
                PKG_INSTALL="dnf install -y"
            fi
            ;;
        *)
            print_error "Unsupported OS: $OS"
            exit 1
            ;;
    esac
    
    print_info "Detected OS: $OS"
}

install_dependencies() {
    print_info "Installing dependencies..."
    $PKG_UPDATE > /dev/null 2>&1
    $PKG_INSTALL curl wget unzip jq openssl > /dev/null 2>&1
    print_success "Dependencies installed"
}

get_server_ip() {
    SERVER_IP=$(curl -s4 ifconfig.me || curl -s4 icanhazip.com || curl -s4 ip.sb)
    if [[ -z "$SERVER_IP" ]]; then
        print_error "Cannot determine server IP"
        exit 1
    fi
    print_info "Server IP: $SERVER_IP"
}

generate_uuid() {
    if command -v uuidgen &> /dev/null; then
        UUID=$(uuidgen)
    else
        UUID=$(cat /proc/sys/kernel/random/uuid)
    fi
    print_info "Generated UUID: $UUID"
}

install_xray() {
    print_info "Downloading and installing Xray-core..."
    
    ARCH=$(uname -m)
    case $ARCH in
        x86_64)
            XRAY_ARCH="64"
            ;;
        aarch64)
            XRAY_ARCH="arm64-v8a"
            ;;
        armv7l)
            XRAY_ARCH="arm32-v7a"
            ;;
        *)
            print_error "Unsupported architecture: $ARCH"
            exit 1
            ;;
    esac
    
    LATEST_VERSION=$(curl -s https://api.github.com/repos/XTLS/Xray-core/releases/latest | jq -r '.tag_name')
    if [[ -z "$LATEST_VERSION" || "$LATEST_VERSION" == "null" ]]; then
        print_error "Cannot get latest Xray version"
        exit 1
    fi
    print_info "Latest Xray version: $LATEST_VERSION"
    
    DOWNLOAD_URL="https://github.com/XTLS/Xray-core/releases/download/${LATEST_VERSION}/Xray-linux-${XRAY_ARCH}.zip"
    
    TMP_DIR=$(mktemp -d)
    cd "$TMP_DIR"
    
    wget -q "$DOWNLOAD_URL" -O xray.zip
    unzip -q xray.zip
    
    mkdir -p "$XRAY_BIN_DIR"
    mkdir -p "$XRAY_CONFIG_DIR"
    mkdir -p "$XRAY_LOG_DIR"
    
    mv xray "$XRAY_BIN_DIR/"
    chmod +x "$XRAY_BIN_DIR/xray"
    
    if [[ -f geoip.dat ]]; then
        mv geoip.dat "$XRAY_CONFIG_DIR/"
    fi
    if [[ -f geosite.dat ]]; then
        mv geosite.dat "$XRAY_CONFIG_DIR/"
    fi
    
    cd /
    rm -rf "$TMP_DIR"
    
    print_success "Xray-core installed successfully"
}

generate_keys() {
    print_info "Generating Reality key pair..."
    
    KEY_OUTPUT=$("$XRAY_BIN_DIR/xray" x25519)
    PRIVATE_KEY=$(echo "$KEY_OUTPUT" | grep "Private key:" | awk '{print $3}')
    PUBLIC_KEY=$(echo "$KEY_OUTPUT" | grep "Public key:" | awk '{print $3}')
    
    if [[ -z "$PRIVATE_KEY" || -z "$PUBLIC_KEY" ]]; then
        print_error "Failed to generate keys"
        exit 1
    fi
    
    print_info "Private Key: $PRIVATE_KEY"
    print_info "Public Key: $PUBLIC_KEY"
}

generate_short_id() {
    SHORT_ID=$(openssl rand -hex 8)
    print_info "Short ID: $SHORT_ID"
}

create_config() {
    print_info "Creating Xray configuration..."
    
    cat > "$XRAY_CONFIG_FILE" << EOF
{
    "log": {
        "loglevel": "warning",
        "access": "/var/log/xray/access.log",
        "error": "/var/log/xray/error.log"
    },
    "inbounds": [
        {
            "listen": "0.0.0.0",
            "port": ${PORT},
            "protocol": "vless",
            "settings": {
                "clients": [
                    {
                        "id": "${UUID}",
                        "flow": "xtls-rprx-vision"
                    }
                ],
                "decryption": "none"
            },
            "streamSettings": {
                "network": "tcp",
                "security": "reality",
                "realitySettings": {
                    "show": false,
                    "dest": "${SNI}:443",
                    "xver": 0,
                    "serverNames": [
                        "${SNI}"
                    ],
                    "privateKey": "${PRIVATE_KEY}",
                    "shortIds": [
                        "${SHORT_ID}"
                    ]
                }
            },
            "sniffing": {
                "enabled": true,
                "destOverride": [
                    "http",
                    "tls"
                ]
            }
        }
    ],
    "outbounds": [
        {
            "protocol": "freedom",
            "tag": "direct"
        },
        {
            "protocol": "blackhole",
            "tag": "block"
        }
    ]
}
EOF
    
    print_success "Configuration created"
}

create_service() {
    print_info "Creating systemd service..."
    
    cat > "$XRAY_SERVICE_FILE" << EOF
[Unit]
Description=Xray Service
Documentation=https://github.com/XTLS/Xray-core
After=network.target nss-lookup.target

[Service]
User=root
CapabilityBoundingSet=CAP_NET_ADMIN CAP_NET_BIND_SERVICE
AmbientCapabilities=CAP_NET_ADMIN CAP_NET_BIND_SERVICE
NoNewPrivileges=true
ExecStart=/usr/local/bin/xray run -config /usr/local/etc/xray/config.json
Restart=on-failure
RestartPreventExitStatus=23
LimitNPROC=10000
LimitNOFILE=1000000

[Install]
WantedBy=multi-user.target
EOF
    
    systemctl daemon-reload
    systemctl enable xray > /dev/null 2>&1
    systemctl start xray
    
    sleep 2
    
    if systemctl is-active --quiet xray; then
        print_success "Xray service started successfully"
    else
        print_error "Failed to start Xray service"
        journalctl -u xray --no-pager -n 20
        exit 1
    fi
}

print_client_config() {
    echo ""
    echo -e "${CYAN}============================================${NC}"
    echo -e "${CYAN}       Xray VLESS-Reality Configuration     ${NC}"
    echo -e "${CYAN}============================================${NC}"
    echo ""
    echo -e "${GREEN}Server Information:${NC}"
    echo -e "  Address:     ${YELLOW}${SERVER_IP}${NC}"
    echo -e "  Port:        ${YELLOW}${PORT}${NC}"
    echo -e "  Protocol:    ${YELLOW}VLESS${NC}"
    echo -e "  UUID:        ${YELLOW}${UUID}${NC}"
    echo -e "  Flow:        ${YELLOW}xtls-rprx-vision${NC}"
    echo -e "  Network:     ${YELLOW}tcp${NC}"
    echo -e "  Security:    ${YELLOW}reality${NC}"
    echo -e "  SNI:         ${YELLOW}${SNI}${NC}"
    echo -e "  Fingerprint: ${YELLOW}chrome${NC}"
    echo -e "  Public Key:  ${YELLOW}${PUBLIC_KEY}${NC}"
    echo -e "  Short ID:    ${YELLOW}${SHORT_ID}${NC}"
    echo ""
    echo -e "${CYAN}============================================${NC}"
    echo ""
    
    VLESS_LINK="vless://${UUID}@${SERVER_IP}:${PORT}?encryption=none&flow=xtls-rprx-vision&security=reality&sni=${SNI}&fp=chrome&pbk=${PUBLIC_KEY}&sid=${SHORT_ID}&type=tcp&headerType=none#VLESS-Reality"
    
    echo -e "${GREEN}VLESS Share Link:${NC}"
    echo -e "${YELLOW}${VLESS_LINK}${NC}"
    echo ""
    echo -e "${CYAN}============================================${NC}"
    echo ""
    echo -e "${BLUE}You can import this link directly into:${NC}"
    echo -e "  - v2rayN / v2rayNG"
    echo -e "  - Qv2ray"
    echo -e "  - NekoRay / NekoBox"
    echo -e "  - Shadowrocket"
    echo -e "  - Clash.Meta / Mihomo"
    echo ""
}

main() {
    clear
    echo -e "${CYAN}"
    echo "  __  __                     ___           _        _ _           "
    echo " \ \/ /_ __ __ _ _   _      |_ _|_ __  ___| |_ __ _| | | ___ _ __ "
    echo "  \  /| '__/ _\` | | | |_____ | || '_ \/ __| __/ _\` | | |/ _ \ '__|"
    echo "  /  \| | | (_| | |_| |_____|| || | | \__ \ || (_| | | |  __/ |   "
    echo " /_/\_\_|  \__,_|\__, |     |___|_| |_|___/\__\__,_|_|_|\___|_|   "
    echo "                 |___/                                            "
    echo -e "${NC}"
    echo -e "${BLUE}VLESS-Reality-XTLS Auto Installer${NC}"
    echo ""
    
    check_root
    check_system
    install_dependencies
    get_server_ip
    generate_uuid
    install_xray
    generate_keys
    generate_short_id
    create_config
    create_service
    print_client_config
    
    print_success "Installation completed!"
}

main "$@"
