# v0.4.11-audio-autoconnect.1 · CarLife 音源修复 v7 + 上车自动连接

本发行包基于上游 `JackieZ123430/mgu-carlife-plus` v0.4.11（`fa961dc`），**仅包含两项实车修复**，其余文件与上游一致。完整逐项说明见 `fork-audio-autoconnect/CHANGES.md` 与根目录 [FORK.md](../FORK.md)（main 分支）。

## 1. CarLife 音源修复 v7（切歌/暂停后无声）

- 修复手机持续推流但车机因 `OEM_MUSIC_SOURCE = DISCONNECTED` 全部 `drop=route`、切歌或暂停后无声、需重启 `carlife.service` 才恢复的问题。
- 移除主动 `Manager::disconnect(1)` / `Manager::start(1)`，避免与原厂 SOME/IP `AudioManager` 竞争；`0x10026` 失焦宽限 6 s，仅做 5 s 节流的纯 `Manager::connect(1)` 自愈。
- `factory-bridge.so`：29,608 B，sha256 `fc468dd6ad06b246be6993d558d0718f8b6968e4879e2294478391991bcc0400`。

## 2. 上车自动连接（Wi-Fi 发现回退）

- `native-menu-runtime.js`：`phone === null` 时不再直接 return，回退到 Wi-Fi UDP 7999 发现手机。
- `carlife-auto-reconnect.js`：`directRetryMs` 从 `30000` 降为 `4000`。
- `receiver/src/` 与 `receiver/prebuilt/payload/` 及两份 sha 清单全部同步。

## 安装方式

**MGU Store（推荐）**：「设置 → 添加来源」输入 `KayipCheung/mgu-carlife-plus`，频道选 **`audio-autoconnect-v0.4.11`**（分支安装），或选 **Releases**（本发行包，`catalog.json` 已指向本 Release 的两个 tgz）；刷新后安装「百度 CarLife（无线）」。

**USB 离线**：解压 `mgu-carlife-plus-v0.4.11-audio-autoconnect.1-usb.zip` 到 U 盘根目录，保留 `mgu-repo/mgu-carlife-plus/`，按 MGU Store 的 USB 安装流程操作。

**增量刷入**：已装上游接收器时，可用 `fork-audio-autoconnect/deploy-audio-v7.sh` / `deploy-auto-connect.sh`（环境变量 `MGU_HOST` / `MGU_SSH_KEY`，带备份、sha 校验和回退命令）。

## 校验

- `tools/check-store-build.py --release-dir dist`：PASS（含 branch/release artifact parity）
- `receiver/tests/session.test.js`：PASS
- 发行包 SHA256 见 `SHA256SUMS`

## 上游归属与许可

Fork 自 `JackieZ123430/mgu-carlife-plus`，保留原作者声明；GPL-3.0-only（见 `LICENSE`）。免费提供，不提供商业销售、付费激活或付费安装支持。
