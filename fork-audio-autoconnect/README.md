# CarLife 音源修复 v7 + 上车自动连接

基于上游 v0.4.11（`fa961dc`），仅两项增量修复：

1. `receiver/native/factory-bridge.c` + `receiver/prebuilt/payload/factory-bridge.so`（v7，`fc468dd6ad06b246be6993d558d0718f8b6968e4879e2294478391991bcc0400`）：移除主动 `Manager::disconnect(1)`/`start(1)`，`0x10026` 失焦延迟 6 s，5 s 节流纯 `Manager::connect(1)` 自愈。
2. `native-menu-runtime.js` Wi-Fi UDP 7999 发现回退 + `carlife-auto-reconnect.js` `directRetryMs = 4000`。

两份 sha 清单已同步；详细记录见 [CHANGES.md](CHANGES.md)。
上游仓库与许可证见根目录 `LICENSE` / `README.upstream.md`（GPL-3.0-only，JackieZ123430）。
