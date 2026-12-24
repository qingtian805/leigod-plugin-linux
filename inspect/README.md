# inspect —— 安装脚本测试沙箱

本目录是 `leigod-plugin-linux` 的**本地测试环境搭建工具**，用于在 overlayfs 沙箱中运行、观察官方安装脚本及其产生的 systemd 服务，尽量不污染宿主系统。

它与项目本身的目标不同：这里不追求安装结果的可验证性，只希望给官方脚本提供一个“随便折腾”的隔离空间。因此：

- 沙箱以当前宿主系统为底；
- 官方脚本的所有改动都写入本目录的 `upper` 层；
- 退出后可直接丢弃 `upper`、`work` 中的内容，还原到干净状态。

> 本目录已在仓库的 `.gitignore` 中被忽略，属于本地开发/调试用的临时环境，不随项目安装分发；沙箱内产生的文件可能包含 root 属主和较大的系统副本，请勿提交到版本库。

## 目录结构

| 路径 | 说明 |
| --- | --- |
| `inspect.sh` | 入口脚本：挂载 overlayfs，并用 `systemd-nspawn` 启动容器 |
| `lower1/` | 只读的“伪装”底层，覆盖 `lower1:/` 中的同名文件 |
| `merged/` | overlayfs 的挂载点，即容器看到的根文件系统 |
| `upper/` | 可写层，容器内所有新增/修改都落在这里 |
| `work/` | overlayfs 工作目录（由内核使用，不要手动改） |

`lower1/` 中目前包含：

- `etc/os-release`：伪装为 SteamOS（Steam Deck）系统，影响脚本的发行版检测；
- `sys/class/dmi/id/product_name`：内容为 `Jupiter`，用于通过 Steam Deck 的硬件识别。

## 工作原理

`inspect.sh` 的核心只有两步：

1. 挂载 overlayfs，把当前宿主根目录 `/` 作为底层，再叠加 `lower1` 进行伪装，可写层指向 `upper`：

   ```bash
   sudo mount -t overlay \
     -o lowerdir=./lower1:/,upperdir=./upper,workdir=./work \
     overlay ./merged
   ```

   `lowerdir` 从左到右优先级递减，所以 `lower1` 中的文件会覆盖宿主 `/` 中的同名文件。

2. 以 `merged` 为根启动一个完整启动流程的容器：

   ```bash
   sudo systemd-nspawn -D ./merged --boot
   ```

   容器内的读写都会记录到 `upper/`，宿主系统的原始文件不会被修改（除非脚本通过其他方式访问宿主）。

## 前置条件

- Linux 系统，内核支持 overlayfs；
- 已安装 `systemd-nspawn`（通常来自 `systemd` 软件包）；
- 需要 root 权限（脚本内部通过 `sudo` 提权）；
- 宿主机上存在 `/etc/os-release` 等正常系统文件（`lowerdir` 以 `/` 为底层）。

脚本启动时会检查 `systemd-nspawn` 是否存在，缺失时直接退出。

## 使用方法

```bash
cd leigod-plugin-linux/inspect
./inspect.sh
```

执行后脚本会：

1. 创建虚拟环境使用的文件系统（overlayfs）；
2. 进入 `systemd-nspawn` 容器
3. 退出容器后，卸载 overlayfs，但不清理构成的文件夹

退出容器：**连续按三次 `Ctrl + ]`**，容器会立即终止并回到宿主 Shell。

## 退出后的清理与重置

容器退出后，脚本会尝试卸载，如果出错请尝试停止所有占用程序并手动卸载：

```bash
cd leigod-plugin-linux/inspect
sudo umount ./merged
```

若要从零开始新一轮测试，卸载后清空可写层和工作层即可：

```bash
sudo rm -r ./upper/* ./work/*
mkdir ./upper ./work
```

## 注意事项

- **这不是安全沙箱**：`systemd-nspawn` 与容器共享内核，且 `lowerdir` 直接包含宿主 `/`。脚本仍以 root 权限运行，具备容器内一切能力，请在可信来源下使用。它解决的是“文件系统污染”和“测试环境复现”问题，而不是恶意代码隔离问题。
- 容器启动后直接使用宿主的 `/etc`、`/usr` 等文件，因此宿主的软件包、systemd 单元和配置会影响测试结果；需要纯净环境时请另备虚拟机或镜像。
- 脚本对 `merged` 的挂载依赖当前工作目录，使用相对路径（`./lower1`、`./upper` 等），请在 `inspect` 目录内执行。
- 若挂载失败，常见原因是 `merged` 之前未卸载干净，或 `upper`/`work` 中残留了不兼容的 overlay 元数据；先按上节清理再重试。
- `upper/` 会持续保留上一次测试的改动，新的测试不会自动还原宿主层，需要自行清理。
