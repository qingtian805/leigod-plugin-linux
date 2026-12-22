# Leigod Plugin — SteamDeck 网络加速器 | 通用 Linux 移植版

[雷神加速器](https://www.leigod.com) 的 SteamDeck 插件兼容层，面向使用 systemd 的、
可变更系统分区的 **x86_64 Linux**。通过外部环境模拟 SteamDeck 硬件后，可使用手机
App 绑定并启动网络加速。

## 原理

| 机制 | 手段 |
|------|------|
| **硬件伪装** | systemd `BindReadOnlyPaths` 劫持 `/sys/class/dmi/id/product_name` → `Jupiter` |
| **系统伪装** | 同上劫持 `/etc/os-release` → `SteamOS` |
| **网卡伪装** | 创建 `dummy` 类型虚拟 `wlan0`，使用持久化的本机专属 MAC |
| **路径修复** | 沙箱中将主机目录 `/opt/leigod/home` 挂载到 `/home/leigod` |
| **进程管理** | systemd `KillMode=control-group` 确保重启时清理所有子进程 |
| **单元沙箱** | 使用 systemd drop-in file 在官方单元文件中添加沙箱设置 |

> **本项目的技术定位：** 通过 systemd 的单元沙箱网络层配置（创建 dummy 接口）模拟 SteamDeck 运行环境，同时隔离程序运行环境

## 系统要求与支持范围

- **架构**：仅 x86_64（amd64）；
- **init**：正在运行的 systemd 249 或更高版本；
- **内核能力**：TUN（必须存在 `/dev/net/tun`）、netfilter/iptables；
- **用户空间依赖**：`curl`、`ip`、`ipset`、`iptables` 或 `nftables`
- **网络**：安装或构建时需要连接雷神下载服务器。
- **可变性**：系统 `/etc/systemd/system` 和 `/opt` 目录可变

## 快速安装

```bash
git clone https://github.com/Husky0c/leigod-plugin-linux.git
cd leigod-plugin-linux
sudo ./install.sh
```

安装脚本会使用官方脚本在沙箱中下载安装雷神插件。

安装后打开手机雷神加速器 App → 绑定设备 → 开始加速。

雷神插件需要防火墙开放以下端口：

- `tcp:5588`：雷神局域网设备绑定
- `udp:6066`：雷神局域网设备发现

## 下载安全

雷神当前提供的下载地址是明文 HTTP，传输层本身无法证明文件来源。因此本项目将允许执行的文件哈希固定在 [`checksums.sha256`](checksums.sha256) 中，并执行以下流程：

1. 下载到权限受限的临时目录；
2. 所有文件完成 SHA-256 校验；
3. 校验全部通过后，才在目标文件系统内原子替换；
4. 任一下载或校验失败时安全退出。

如果雷神更新远端文件，安装会因哈希变化而失败。这是预期的安全行为。维护者应通过可信、独立渠道取得并审核新文件后，再更新版本号和哈希；不要关闭或绕过校验。

为防止闭源升级程序绕过上述校验，`acc_upgrade_monitor` 默认不启动。建议通过本仓库的新版本更新。如果明确接受未经过本仓库固定哈希验证的自动更新风险，可使用 systemd drop-in 显式启用：

```ini
[Service]
Environment=LEIGOD_ENABLE_UPDATER=1
```

## 文件结构

```text
leigod-plugin-linux/
├── install.sh                    # 通用安装脚本
├── uninstall.sh                  # 通用卸载脚本
├── THIRD_PARTY_NOTICES.md        # 第三方文件及许可边界
├── src/                          # 沙箱资源文件
│   ├── sandbox                   # 下载、校验与原子安装
│   └── device-mac.sh             # 生成并持久化设备 MAC
├── opt/leigod/
│   ├── acc-gw.router.amd64       # 雷神加速主程序（下载时获取）
│   ├── acc_upgrade_monitor       # 升级程序副本（默认不启动）
│   ├── steamdeck_acc_monitor.sh  # 进程守护脚本
│   ├── leigod_uninstall.sh       # 安全卸载脚本
│   ├── fake_os-release           # 伪造 SteamOS 信息
│   ├── fake_product_name         # 伪造 Jupiter 硬件名
│   └── config/
│       ├── accelerator.ini       # 雷神加速器配置
│       ├── accelerator           # OpenWrt 兼容占位文件
│       ├── acc_version.ini       # 版本信息
│       ├── new_upgrade_conf.json # 升级策略配置
│       └── ipdatacloud_country.xdb  # IP 地理位置数据库（下载时获取）
├── systemd/
│   └── leigod_plugin.service     # systemd 服务单元
├── debian/                       # dpkg-deb 元数据和维护脚本
├── tests/                        # 自动测试
├── .github/workflows/            # CI 与源码 Release 工作流
```

## 服务管理

```bash
sudo systemctl status  leigod_plugin.service
sudo systemctl restart leigod_plugin.service
sudo systemctl stop    leigod_plugin.service
sudo journalctl -xeu   leigod_plugin.service
```

监控脚本直接写入 journald，不再无限追加自己的日志文件。systemd 负责日志轮转；
闭源程序需要的 `/tmp/acc` 位于 `PrivateTmp` 隔离空间、权限为 `0700`，其主日志默认
超过 50 MiB 时截断。服务锁位于权限为 `0700` 的 `/run/leigod`，并通过原子目录
创建；设备 MAC 位于 `/var/lib/leigod`，用于跨重装保持身份。

## 卸载

```bash
cd leigod-plugin-linux
sudo ./uninstall.sh
```

卸载脚本不会清空宿主机共享的 iptables 表。服务会先收到停止信号，以便核心程序清理其规则；如异常退出后网络状态仍有残留，安全做法是重启系统，不要执行 `iptables -t mangle -F`。

默认卸载会保留 `/var/lib/leigod/device-mac`。如需同时清除绑定身份：

```bash
sudo LEIGOD_PURGE_STATE=1 ./uninstall.sh
```

## 许可声明

本项目包含源自 [Husky0c](https://github.com/Husky0c/leigod-plugin-linux) 的代码，其版权声明与 MIT 许可文本见 LICENSE-Husky0c。

## 免责声明

本仓库**不含**雷神官方二进制文件。所有脚本仅通过 systemd 的沙箱环境在**外部模拟** SteamDeck 运行环境，使未修改的雷神官方二进制在普通 PC 上正常运行。

`acc-gw.router.amd64` 和 `ipdatacloud_country.xdb` 由安装/构建脚本下载并校验，
版权归雷神所有。仓库根目录 MIT License 只覆盖本项目原创代码，不覆盖雷神二进制、
数据库、配置或上游衍生内容；具体边界见
[`THIRD_PARTY_NOTICES.md`](THIRD_PARTY_NOTICES.md)。使用及再分发前需遵守雷神
服务条款并取得必要授权。

本项目仅供学习研究。请遵守当地法律法规。

## 友链

- [LINUX DO](https://linux.do) - 友好的科技前沿爱好者社区
