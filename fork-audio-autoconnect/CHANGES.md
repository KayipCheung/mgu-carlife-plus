# 修改记录（相对上游 `JackieZ123430/mgu-carlife-plus` v0.4.11）

本仓库仅收录两项修复；其余 `receiver/` 文件与上游 v0.4.11 一致。上游变更记录见 [CHANGELOG.md](CHANGELOG.md)。

---

## 1. CarLife 音源修复 v7（提交 `fix(audio)`）

### 现象与根因

- 手机 CarLife+ 持续推送 PCM，车机日志却是 `Wireless factory audio: x/y samples forwarded, media route state=1`（`OEM_MUSIC_SOURCE = DISCONNECTED`），全部 `drop=route`；切歌或暂停后无声，须重启 `carlife.service` 才恢复。
- 触发点：`0x20` iDrive 媒体键 / `0x10026` 焦点 inactive → active。
- v1–v6 主动 `Manager::disconnect(1)`、`music_status(0)`、`Manager::start(1)` 与`假拥有`自愈，会和原厂 SOME/IP `AudioManager` 状态机竞争：v6 在切歌后日志全是 `1 -> 1`，永久锁死。
- 反汇编 `_libCarLife.so` 确认 `CommandChannelStub::setPlayerReady` 只是内部 bool，路由由原厂 SOME/IP 状态机管理。

### v7 实现

文件：`receiver/native/factory-bridge.c`（Zig 0.13.0，`-target x86_64-linux-gnu.2.24 -O2 -s -shared -fPIC -Wall -Wextra -Werror` 编译）、`receiver/prebuilt/payload/factory-bridge.so`。

- `MUSIC_FOCUS_GRACE_MS 6000` + `music_focus_loss_ms`：`0x10026` inactive 延迟 6 s 才转发 `OnMediaStatusChanged(0)`，覆盖切歌/短暂停的瞬时失焦。
- `music_stop_ms` + `0x30002` 流停止跟踪。
- `restore_music_route(reason)`：仅当 `audio.connect` 可用且 `audio_route_state(OEM_MUSIC_SOURCE) != OEM_AUDIO_CONNECTED` 时，按 5 s 节流调用**纯** `Manager::connect(1)`；日志 `[factory-bridge] music route reconnect (%s): %d -> %d`。
- `music_source_available()` 返回 `true`，不再以本地 `music_route_owned` 猜测阻断 PCM 格式/激活。
- 完全移除主动 `Manager::disconnect(1)` 与 `Manager::start(1)` 调用（仅保留 `dlsym` 兼容字段）。
- 状态 JSON 新增 `musicFocusLossPending`。

### 版本与实测

| 版本 | so 大小 | sha256 前缀 | 说明 |
|---|---|---|---|
| 上游 | 27,904 B | `6eeb10f8` | 只被动检测音乐源 |
| v4 | 29,320 B | `5e37ab2e` | 补连 `Manager::connect(1)`，仍有主动抢占 |
| v6 | 29,832 B | — | 主动 disconnect + 自愈，切歌会锁死 `1 -> 1` |
| **v7** | **29,608 B** | **`fc468dd6`** | 纯 connect 重连 + 6 s 失焦宽限，当前发布版 |

完整 sha256：`fc468dd6ad06b246be6993d558d0718f8b6968e4879e2294478391991bcc0400`；同步到 `receiver/prebuilt/payload-manifest.json` 与 `receiver/prebuilt/component.json`。

实车验证（UTC 14:02:59–14:03:19）：真实路由波动 `4 -> 5`（266 包 PCM drop）后，v7 两次 `music route reconnect (pcm): 5 -> 5`，14:03:06 自动回到 `route=4`，drop 停在 266 不再增长，PCM 持续转发。部署保留合并的 `LD_PRELOAD` hook（`factory-bridge.so:carlife_libusb_hook.so`），`install-state.json` 中 `installed` sha 同步后可被官方 deactivate 正常回退。

---

## 2. 上车自动连接 Wi-Fi 发现回退（提交 `fix(autoconnect)`）

### 现象与根因

- 车机菜单「上车自动连接」开关已开，但仍必须手点「CarLife 手机」才连上。
- 自动直连 `prepareDirectConnection()` 只走 `p18_bluetooth.py --select` 的蓝牙 SPP 广播路径，OPPO 等手机后台不广播 CarLife+ SPP；而手动入口走 `carlife-wireless.js` 的 UDP 7999 `CarlifeHost` Wi-Fi 发现路径。

### 实现

- `receiver/src/native-menu-runtime.js`（同步到 `receiver/prebuilt/payload/native-menu-runtime.js`）：`phone === null` 时回退 `backend.connect('wireless', undefined, request)`，复用 `onFirstFrame → show → showAutomatically` 自动切换投屏；日志 `Wireless CarLife Wi-Fi phone discovered; starting automatic connection`。
- `receiver/src/carlife-auto-reconnect.js`（同步到 `receiver/prebuilt/payload/carlife-auto-reconnect.js`）：`directRetryMs` 由 `30000` 改为 `4000`，缩短 Wi-Fi 发现回退等待。
- 两份 `payload-manifest.json` / `component.json` 的对应 sha256 同步更新。

### 实测

部署后 `carlife.service` active（NRestarts=0），`/run/owner-carlife-wireless/menu.log` 出现 `Wireless CarLife automatic connection enabled`，自动连接开关保持开启；手机打开 CarLife+ 后自动走 Wi-Fi 发现连接，无需点击车机菜单。

---

## 校验与回退

```sh
python3 tools/verify-release.py
bash -n deploy/deploy-audio-v7.sh
bash -n deploy/deploy-auto-connect.sh
```

回退：执行对应部署脚本打印的备份还原命令（还原 `factory-bridge.so` + `install-state.json` 或两个 JS），再 `systemctl restart carlife.service`。
