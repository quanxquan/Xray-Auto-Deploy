# Xray VLESS-Reality Auto Installer

## Overview
A bash script repository for automated Xray-core installation with VLESS-Reality-XTLS configuration. This script is designed to be hosted on GitHub and run on Linux servers.

## Project Structure
```
/
├── install_xray.sh    # Main installation script
├── README.md          # Usage documentation
├── LICENSE            # MIT License
└── replit.md          # Project metadata
```

## Current State
- Complete MVP implementation
- Script includes all core features:
  - Automated Xray-core installation
  - UUID generation
  - Reality key pair generation
  - VLESS-Reality-XTLS configuration
  - Systemd service setup
  - Client configuration output

## Key Features
1. **Auto-detection**: Detects OS type (Ubuntu/Debian/CentOS/RHEL/Fedora)
2. **UUID Generation**: Uses uuidgen or /proc/sys/kernel/random/uuid
3. **Key Generation**: Uses Xray's built-in x25519 command
4. **Configuration**: VLESS-Reality with flow empty, SNI: www.microsoft.com
5. **Output**: Server IP, Port, UUID, Public Key, and VLESS share link

## Recent Changes
- 2024: Initial creation of install_xray.sh
- Added comprehensive README.md
- Added MIT License

## Usage
This script is meant to be run on a target Linux server:
```bash
bash <(curl -sL https://raw.githubusercontent.com/quanxquan/Xray-Auto-Deploy/main/install_xray.sh)
```

## Notes
- Script requires root privileges
- Default port: 443
- Default SNI: www.microsoft.com
- Supports x86_64, ARM64, ARMv7 architectures
