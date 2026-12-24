# Leigod Plugin — SteamDeck 网络加速器 | 通用 Linux 移植版

[雷神加速器](https://www.leigod.com) 的 SteamDeck 插件兼容层，面向使用 systemd 的、
可变更系统分区的 **x86_64 Linux**。通过外部环境模拟 SteamDeck 硬件后，可使用手机
App 绑定并启动网络加速。

## 原理

通过 systemd 单元沙箱为官方插件插件模拟 SteamDeck 运行环境。尽量隔离沙箱内与主机的文件系统。

*    **硬件伪装**：systemd `BindReadOnlyPaths` 劫持 `/sys/class/dmi/id/product_name` → `Jupiter`
*    **系统伪装**：同上劫持 `/etc/os-release` → `SteamOS`
*    **网卡伪装**：创建 `dummy` 类型虚拟 `wlan0`，MAC 地址目前硬编码在脚本中，有需要可以修改 `src/scripts/dummy.sh` 文件
* **文件系统隔离**：文件系统默认只读，主机目录 `/opt/leigod/home` 挂载到 `/home/leigod`，`/run`(`/var/run`)和 `/tmp` 目录挂载临时文件系统
*    **进程管理**：systemd `KillMode=control-group` 确保重启时清理所有子进程
*    **单元沙箱**：使用 systemd drop-in file 在官方单元文件中添加沙箱设置

> 下一步：使用 260 提供的 RootMStack 完成文件系统隔离

## 系统要求与支持范围

- **架构**：仅 x86_64（amd64）；
- **init**：正在运行的 systemd 250 或更高版本；
- **内核能力**：TUN（必须存在 `/dev/net/tun`）、netfilter/iptables；
- **用户空间依赖**：`curl`、`ip`、`ipset`、`iptables` 或 `nftables`
- **网络**：安装或构建时需要连接雷神下载服务器。
- **可变性**：系统 `/etc/systemd/system` 和 `/opt` 目录可变

## 快速开始

### 安装

```bash
git clone https://github.com/Husky0c/leigod-plugin-linux.git
cd leigod-plugin-linux
sudo ./install.sh
```

安装脚本会使用官方脚本在沙箱中下载安装雷神插件。

### 绑定与使用

**注意**：雷神在 SteamDeck 设备上绑定的是 wlan0 接口的 MAC 地址，请在绑定前修改脚本 `src/scripts/dummy.sh`

安装后打开手机雷神加速器 App → 绑定设备 → 开始加速。

若搜索不到设备，请检查防火墙设置。雷神插件需要向局域网开放以下端口：

- `tcp:5588`：雷神局域网设备绑定
- `udp:6066`：雷神局域网设备发现

**注意**：雷神会在开启加速后修改 nftables 或 iptables，请**不要**在此刻进行规则持久化操作

### 停止加速

1. 在手机端主机页面停止加速，此时雷神会向插件发送消息清理路由规则并停止 tun 设备
2. **停止雷神计时**
3. 停止插件
    ```bash
    sudo systemctl stop leigod_plugin.service
    ```
4. 如果此时设备上还有 tun_PC 设备，可以手动清理
    ```bash
    sudo ip link delete name tun_PC
    ```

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
├── install.sh                    # 安装脚本
├── uninstall.sh                  # 卸载脚本
├── THIRD_PARTY_NOTICES.md        # 第三方文件及许可边界
├── inspect/                      # 简单测试沙箱环境
├── src/
│   ├── sandbox/                  # 沙箱资源文件
│   ├── scripts/                  # 沙箱支持脚本
│   └── systemd/                  # 沙箱 systemd drop-in 文件
├── tests/                        # 自动测试
└── .github/workflows/            # CI 与源码 Release 工作流
```

## 服务管理

目前雷神加速器官方插件的 systemd 服务名称为 `leigod_plugin.service`

* 启动服务
    ```bash
    sudo systemctl status  leigod_plugin.service
    ```
* 重启服务
    ```bash
    sudo systemctl restart leigod_plugin.service
    ```
* 停止服务
    ```bash
    sudo systemctl stop    leigod_plugin.service
    ```

> 目前由于官方监控脚本在 systemd 下发 SIGTERM 时不会停止子进程导致残留，因此覆盖其停止方式为 `KillMode=control-group`。但此方法会导致脚本返回退出码 143，进而被 systemd 认为单元失败。这是正常的，但导致服务停止后只能使用 `sudo systemctl restart leigod_plugin.service` 再次启动。

## 卸载

**在执行卸载前，请先停止雷神服务，以清理路由规则和 tun 设备**
```bash
sudo systemctl stop leigod_plugin.service
sudo ip link delete name tun_PC
```

```bash
cd leigod-plugin-linux
sudo ./uninstall.sh
```

卸载脚本不会清空宿主机共享的 iptables 表。服务会先收到停止信号，以便核心程序清理其规则；如异常退出后网络状态仍有残留，安全做法是重启系统，不要执行 `iptables -t mangle -F`。

```bash
sudo LEIGOD_PURGE_STATE=1 ./uninstall.sh
```

## 许可与免责声明

本仓库**不是**雷神加速器项目，与雷神加速器官方无关。仓库根目录 MIT License 只覆盖本项目原创代码，不覆盖雷神二进制、数据库、配置或上游衍生内容。

本仓库**不含**雷神官方文件。所有脚本仅通过 systemd 的沙箱在**外部模拟** SteamDeck 运行环境，使未修改的雷神官方安装器和二进制在普通 PC 上正常运行。

本项目包含源自 [Husky0c](https://github.com/Husky0c/leigod-plugin-linux) 的代码，其版权声明与 MIT 许可文本见 LICENSE-Husky0c。

雷神安装安装器与加速插件版权归雷神所有。具体边界见[`THIRD_PARTY_NOTICES.md`](THIRD_PARTY_NOTICES.md)。使用及再分发前需遵守雷神服务条款并取得必要授权。

本项目仅供学习研究。请遵守当地法律法规。

## 友链

- [LINUX DO](https://linux.do) - 友好的科技前沿爱好者社区
- [Husky0c](https://github.com/Husky0c) - 本仓库代码的上游作者
