# Xray VLESS-Reality Auto Installer

一键自动安装配置 Xray VLESS-Reality-XTLS 代理服务器脚本。

## 功能特性

- 自动检测系统类型（支持 Ubuntu/Debian/CentOS/RHEL/Fedora/Rocky/AlmaLinux）
- 自动安装最新版 Xray-core
- 自动生成 UUID
- 自动生成 Reality 公钥和私钥
- 自动配置 VLESS-Reality-XTLS 协议
- Flow 留空（兼容性更好）
- SNI 默认使用 www.microsoft.com
- 自动启动 Xray 服务并设置开机自启
- 输出客户端配置信息和分享链接

## 系统要求

- Linux 服务器（Ubuntu/Debian/CentOS/RHEL/Fedora/Rocky/AlmaLinux）
- Root 权限
- x86_64 / ARM64 / ARMv7 架构

## 一键安装

```bash
bash <(curl -sL https://raw.githubusercontent.com/YOUR_USERNAME/xray-reality-installer/main/install_xray.sh)
```

或者下载后运行：

```bash
wget https://raw.githubusercontent.com/YOUR_USERNAME/xray-reality-installer/main/install_xray.sh
chmod +x install_xray.sh
sudo ./install_xray.sh
```

## 配置说明

安装完成后会自动输出以下信息：

| 配置项 | 说明 |
|--------|------|
| Address | 服务器 IP 地址 |
| Port | 监听端口（默认 443） |
| Protocol | VLESS |
| UUID | 自动生成的用户 ID |
| Flow | 留空 |
| Network | tcp |
| Security | reality |
| SNI | www.microsoft.com |
| Fingerprint | chrome |
| Public Key | Reality 公钥（客户端使用） |
| Short ID | 短 ID |

## 客户端配置

脚本会自动生成 VLESS 分享链接，可直接导入以下客户端：

- **Windows**: v2rayN, Qv2ray, NekoRay
- **macOS**: V2RayXS, Qv2ray, NekoRay
- **Linux**: Qv2ray, NekoRay, v2rayA
- **Android**: v2rayNG, NekoBox
- **iOS**: Shadowrocket, Stash

## 文件位置

| 文件 | 路径 |
|------|------|
| Xray 程序 | `/usr/local/bin/xray` |
| 配置文件 | `/usr/local/etc/xray/config.json` |
| 日志目录 | `/var/log/xray/` |
| 服务文件 | `/etc/systemd/system/xray.service` |

## 常用命令

```bash
# 查看服务状态
systemctl status xray

# 启动服务
systemctl start xray

# 停止服务
systemctl stop xray

# 重启服务
systemctl restart xray

# 查看日志
journalctl -u xray -f

# 查看配置
cat /usr/local/etc/xray/config.json
```

## 卸载

```bash
systemctl stop xray
systemctl disable xray
rm -rf /usr/local/bin/xray
rm -rf /usr/local/etc/xray
rm -rf /var/log/xray
rm -f /etc/systemd/system/xray.service
systemctl daemon-reload
```

## 注意事项

1. 请确保服务器的 443 端口未被占用
2. 如果使用云服务器，请在安全组中放行 443 端口
3. 建议使用全新系统安装
4. Reality 协议无需域名和证书

## License

MIT License
