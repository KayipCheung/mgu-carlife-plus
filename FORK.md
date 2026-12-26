# 本 Fork 的改动说明

本仓库 fork 自 [`JackieZ123430/mgu-carlife-plus`](https://github.com/JackieZ123430/mgu-carlife-plus)，仅包含**两项**针对实车问题的增量修复，其余文件保持上游原样。

- **默认分支 `main`**：与上游保持同步（当前 0.4.15，`64a84f3`），**不夹带任何本地代码改动**，方便随时拉取上游更新。
- **修复分支 [`audio-autoconnect-v0.4.11`](https://github.com/KayipCheung/mgu-carlife-plus/tree/audio-autoconnect-v0.4.11)**（`9269bba`）：基于上游 v0.4.11（`fa961dc`），收录下面两项修复。详细逐项记录见该分支的 [`fork-audio-autoconnect/CHANGES.md`](https://github.com/KayipCheung/mgu-carlife-plus/blob/audio-autoconnect-v0.4.11/fork-audio-autoconnect/CHANGES.md)。

## 1. CarLife 音源修复 v7（切歌/暂停后无声）

- 现象：手机持续推送 PCM，车机却因 `OEM_MUSIC_SOURCE = DISCONNECTED` 全部 `drop=route`；切歌或暂停后无声，需重启 `carlife.service` 才恢复。
- 根因：v1–v6 桥接主动调用 `Manager::disconnect(1)` / `Manager::start(1)` 与原厂 SOME/IP `AudioManager` 状态机竞争，切歌时会锁死在 `1 -> 1`。
- 改动：`receiver/native/factory-bridge.c` 与预编译 `receiver/prebuilt/payload/factory-bridge.so`（29,608 B，sha256 `fc468dd6ad06b246be6993d558d0718f8b6968e4879e2294478391991bcc0400`）：移除全部主动 `disconnect`/`start`，`0x10026` 失焦宽限 6 s，仅以 5 s 节流做纯 `Manager::connect(1)` 自愈。

## 2. 上车自动连接（Wi-Fi 直连发现回退）

- 现象：等待原车蓝牙配对信息时 `phone === null` 直接 return；无线直连重试间隔 30 s，上车偶发不自动连接。
- 改动（均在 `receiver/src/` 与 `receiver/prebuilt/payload/` 同步）：
  - `native-menu-runtime.js`：`phone === null` 时回退到 Wi-Fi UDP 7999 发现手机，不再空等蓝牙配对；
  - `carlife-auto-reconnect.js`：`directRetryMs` 由 `30000` 改为 `4000`。
- 两份 sha 清单（`payload-manifest.json`、`component.json`）已同步刷新，`tools/check-store-build.py` 与 `receiver/tests/session.test.js` 均通过。

## 如何安装含修复的版本

1. MGU Store →「设置 → 添加来源」输入 `KayipCheung/mgu-carlife-plus`；
2. 频道选择 **`audio-autoconnect-v0.4.11`**（不要选 `main`，`main` 是未改动的上游 0.4.15）；
3. 刷新后安装「百度 CarLife（无线）」。

若车机已装上游接收器、只想增量刷这两处，可用修复分支 `fork-audio-autoconnect/` 下的 `deploy-audio-v7.sh` / `deploy-auto-connect.sh`（通过 `MGU_HOST` / `MGU_SSH_KEY` 传入车机地址与密钥，带备份、sha 校验和回退命令）。

## 为什么基于 v0.4.11

上游 0.4.14 / 0.4.15 仍未修复上述两处（`factory-bridge.c` 仍调用 `audio.disconnect`、`native-menu-runtime.js` 仍 `phone === null` 直接 return、`directRetryMs=30000`）。v0.4.11 的桥接与实车已验证版本逐字节一致，基于它做分支零冲突、最小可验证；后续如需要将两项修复移植进 `main`（0.4.15），需用 Zig 重新编译桥接 `.so` 并复测。

## 上游归属与许可证

本仓库保留上游仓库与作者声明，源码采用 **GPL-3.0-only**（见 [`LICENSE`](LICENSE) 与 [`THIRD_PARTY_NOTICES.md`](THIRD_PARTY_NOTICES.md)）。本项目免费提供，不提供商业销售、付费激活或付费安装支持；此政策不限制许可证授予的商业分发权利。
