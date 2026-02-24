# SteamGuardHelper

一个面向 iOS 版 Steam（`com.valvesoftware.Steam`）的插件，用于直接导入、导出和管理 Steam Guard 令牌。

## 解决什么问题

如果你已经在 Android、SDA（Steam Desktop Authenticator）或 ASF 上绑定了 Steam 手机令牌，直接换到 iOS 上使用通常只能解绑再重绑，会触发 15 天交易和市场冷却。

这个插件直接按 iOS Steam 原生的 Keychain 格式读写令牌数据：
- 把现有令牌直接导入 iOS Steam，**不需要解绑重绑，不触发交易冷却**；
- 把 iOS Steam 里已有的令牌导出成 `.maFile` 或整包 JSON，方便备份或迁移到其他设备；
- 在同一台手机上同时保存和查看多个账号的 5 位动态验证码与恢复码。

已在 iPhone 15 Pro Max（iOS 17.2，roothide Dopamine）+ Steam v3.10.14 上实测通过。

## 功能

- **导入令牌**：支持选择文件或直接粘贴 JSON，兼容三种格式：
  - SDA `.maFile`（SteamID 在 `Session.SteamID` 或顶层 `steamid`）
  - Android 导出 JSON / 原始 `Steamguard-<steamid>` 文件（缺 `steamid` 时自动从文件名提取，也支持手动补填）
  - iOS 原生整包 JSON（`{"accounts": {"<steamid>": {...}}}`）
- **写入前校验与核对**：自动检查 `shared_secret` 的 Base64 合法性、核对它与 `uri` 内 Base32 密钥是否一致，并实时算出当前 5 位验证码，确认与旧设备一致后再写入。
- **导出与备份**：
  - 单账号导出兼容 SDA / ASF / Android 的 `.maFile`（支持保存文件或复制 JSON）
  - 导出 iOS 原生整包 JSON（一次性备份当前设备上的全部账号，换机或重装时可直接整包导回）
  - 界面内查看和复制恢复码（`revocation_code`，默认遮罩）
- **多账号查看**：列出当前 Keychain 中的所有账号，实时刷新 5 位验证码并标注当前登录账号，点击验证码即可复制。

## 使用方法

1. 打开 iOS Steam，切到底部中间的 **Steam 令牌** 页。
2. 点击顶部导航栏右上角头像左侧的**蓝色钥匙图标**，打开「令牌管理」面板。
3. 点右上角 `+` 导入令牌，核对实时验证码无误后确认写入。
4. 写入或删除后，**冷重启一次 Steam**（划掉后台重新打开），原生令牌和交易确认即会生效。

## 安装

### 越狱设备（roothide / rootless）

在 `dist/`（或 Releases）中下载对应架构的 `.deb` 安装，然后重启 Steam：
- **roothide**（如 Dopamine roothide）：`com.steamguard.helper_*_iphoneos-arm64e.deb`
- **rootless**（如 Dopamine / palera1n rootless）：`com.steamguard.helper_*_iphoneos-arm64.deb`

> 如在越狱隐藏工具中屏蔽了 Steam，请确保允许 Steam 加载插件。

### 未越狱设备（IPA 重签注入）

`SteamGuardHelper.dylib` 不依赖 `CydiaSubstrate` / `ElleKit`，仅链接系统框架，可以直接注入脱壳后的 Steam IPA 重签安装：

1. 准备脱壳后的 iOS Steam `.ipa` 和编译好的 `SteamGuardHelper.dylib`。
2. 使用任意注入工具（如 `insert_dylib`、`optool`、Sideloadly、Esign、轻松签等）将 `SteamGuardHelper.dylib` 注入到 `Steam Mobile.app` 中。
3. 使用你的签名证书重签并安装到手机即可。

> 注意：重签版 Steam 的 Bundle ID 或 Team ID 如果与 App Store 原版不同，Keychain 数据彼此隔离，不会覆盖原版 Steam 的数据。

## 从源码编译

需要本机已配置 Theos（构建 `roothide` 包需配置 `~/theos-roothide`）：

```bash
# 同时构建 rootless deb、roothide deb 和用于 IPA 注入的 dylib
./scripts/build.sh all

# 或单独构建
./scripts/build.sh rootless
./scripts/build.sh roothide
```

产物输出在 `dist/` 目录下。

运行核心解析与 TOTP 单元测试（macOS）：

```bash
clang -fobjc-arc -Isrc -framework Foundation \
  src/Core/SGTOTPGenerator.m src/Core/SGTokenModel.m src/Core/SGTokenParser.m \
  tests/test_core.m -o tests/run_tests && ./tests/run_tests
```

## 安全提醒

导出的 `.maFile` 和 JSON 文件包含明文密钥（`shared_secret`、`identity_secret`、`revocation_code`），拿到这些数据即可生成验证码和通过交易确认。备份文件请离线妥善保存，不要上传到网盘或分享给他人。
