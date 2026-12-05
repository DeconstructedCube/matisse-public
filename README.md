# matisse-public — Redmi K50 Pro (MT6983 / Linux 5.10.209) Kernel Module Loader & KernelSU Late-Load

针对 **Redmi K50 Pro (`matisse`, MediaTek Dimensity 9000 / MT6983, Linux `5.10.209-android12-9`)** 在未解锁 Bootloader 环境下的本地内核凭证配置与 **KernelSU LKM `late-load`** 装载套件（纯 Android Termux + Shizuku 方案）。
---

## 一、工作原理

1. **基址偏移测算**：利用 `KernelSnitch` futex 哈希侧信道测量内核线性映射与镜像偏移。
2. **Stage R (`real_cred` 配置)**：通过 `pselect` `fd_set` 内存排布与 `rt_mutex_adjust_prio_chain` 链遍历，将目标子进程的 `task->real_cred` 指向 `init_cred`（获取全部能力位 `CapEff=000001ffffffffff`）。
3. **Stage E5 (SELinux 状态调整)**：将内核 `selinux_state.enforcing` 置零，切换至 Permissive 状态。
4. **Stage C (`cred` 配置与模块装载)**：配置目标子进程的 `task->cred = init_cred`，在 `uid=0` 生效时自动拉起 `/data/local/tmp/ksu_go.sh`，修补 SELinux 策略并通过 `ksud late-load`（或 `insmod` 回退）加载 KernelSU LKM。
5. **进程常驻保护 (`PSELECT_HOLD=1`)**：常驻进程保持挂起，不调用 `_exit()` 释放重构的页表与结构体，规避 `lock_page_memcg` / `page_remove_rmap` 异常退出；同时切勿向持有 `init_cred` 的挂起进程发送 `SIGKILL`（避免触发系统保护机制终止）。

---

## 二、环境要求与适用边界

- **严格限定机型与内核**：仅适用于 **Redmi K50 Pro (`matisse`)** + **`5.10.209-android12-9-*`**（如 HyperOS `OS2.0.6.0.ULKCNXM`）。脚本内置硬件与内核版本门禁，非目标设备会自动拒绝执行内核写入。
- **运行环境**：
  - **Termux**（已安装 `clang`, `make`）
  - **Shizuku**（已启动服务，并将 `rish` 与 `rish_shizuku.dex` 导出至 `~/`）
  - **KernelSU 管理器**（v3.3.0，用于提供 `ksud` 及管理 root 权限）

---

## 三、使用方法（Termux）

### 0. 全新 Termux 一键准备（仅首装执行一次）

全新安装的 Termux（仅带 `git`）缺少 `clang` 与 `make`，先执行一次初始化脚本自动安装编译链并整理 `rish` 权限：

```bash
bash tools/setup_termux.sh
```

### 1. 环境与编译自检（零内核写入）

```bash
bash ksu_persist.sh --preflight
```

该命令会自动校验 Shizuku (`rish`) 连通性、目标机型/内核版本，并在 `payload_src/mt87_build` 下使用 Termux `clang` 编译 `preload.so`。
### 2. 执行模块装载流程
```bash
bash ksu_persist.sh
```

（或调用兼容入口 `bash tools/termux_one_round.sh`）

- 若当前 boot 已加载 `kernelsu` 模块，脚本会直接提示并退出（传入 `--force` 可强制重跑）。
- 单轮耗时约 6–10 分钟（含 Stage R 20s 窗口、285s 线程退场等待、Stage E5 以及 Stage C 45s 窗口）。
- 若未命中或中途需要重跑，请**先手动重启手机**后再执行下一轮，切勿 `kill -9` 残留的 `sleep 180` 挂起进程。

---

## 四、目录结构

```text
ksu_persist.sh              主执行脚本（环境门禁 / 自动构建 / 部署 / R -> E5 -> C -> KSU 装载）
payload_src/mt87_build/     核心动态库源码与 Makefile（支持 Termux clang 原生直接编译）
ko_patched/                 适配 5.10.209 (android12-5.10) 的 KernelSU LKM 模块变体
tools/
  setup_termux.sh           全新 Termux 环境一键初始化（安装 clang/make、配置 rish 权限并编译）
  termux_one_round.sh       ksu_persist.sh 的快捷调用入口
  ksu_go.sh                 uid=0 达成后由 preload.so 自动触发的策略修补与 ksud 装载脚本
  fdshield.sh               文件描述符占位脚本（保护低号 FD 3..60 不被内部 pipe/clone 冲掉）
  pstore_grab.sh            通过 Shizuku 提取 /sys/fs/pstore 崩溃日志
  elfinspect.py             静态检查 .ko 模块 ELF 段表与 modinfo
  sched_probe_device.sh     设备端 cgroup 与调度延迟探测脚本
```

---

## 五、许可与免责声明

- 本项目仅供自有设备的安全研究与学习使用，请勿用于未授权设备。
- 仓库遵循 **GPL-3.0** 许可（详见 [`LICENSE`](LICENSE)、[`NOTICE.md`](NOTICE.md)、[`SECURITY.md`](SECURITY.md) 及 [`payload_src/PROVENANCE.md`](payload_src/PROVENANCE.md)）。
