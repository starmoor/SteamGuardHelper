# SteamGuardHelper

在 iOS 版 Steam（`com.valvesoftware.Steam`）中直接导入、导出和管理 Steam Guard 令牌。

## 解决什么问题

如果 Steam 手机令牌原本绑在 Android、SDA（Steam Desktop Authenticator）或 ASF 上，想换到 iOS 上使用，常规做法只能先解绑再重绑，会触发 15 天交易和市场冷却。

这个插件按 iOS Steam 原生的 Keychain 格式直接读写令牌：
- 把已有令牌导入 iOS Steam，不需要解绑重绑，不触发交易冷却；
- 把 iOS Steam 里的令牌导出为 `.maFile` 或整包 JSON，方便备份或迁到其他设备；
- 在同一台手机上同时保存和查看多个账号的 5 位动态验证码与恢复码。

已在 iPhone 15 Pro Max（iOS 17.2，roothide Dopamine）+ Steam v3.10.14 上实测通过。

## 使用方法

1. 打开 iOS Steam，切到底部中间的 **Steam 令牌** 页。
2. 点击顶部导航栏右上角头像左侧的**钥匙图标**，打开「令牌管理」面板。
3. 点右上角 `+` 选择文件或粘贴 JSON，核对实时生成的 5 位验证码与旧设备一致后确认写入。
4. 写入或删除后，**冷重启一次 Steam**（划掉后台重新打开），原生令牌和交易确认即会生效。

## 导入格式与字段说明

支持直接导入以下三种格式（从文件选择或粘贴 JSON 均可）：
- SDA `.maFile`（SteamID 在 `Session.SteamID` 或顶层 `steamid`）
- Android 导出 JSON / 原始 `Steamguard-<steamid>` 文件（缺 `steamid` 时会自动从文件名提取，也可以在界面手动补填）
- iOS 原生整包 JSON（`{"accounts": {"<steamid>": {...}}}`）

### 字段说明

| 字段 | 是否必填 | 说明 |
| --- | --- | --- |
| `shared_secret` | 必填 | Base64 编码的 20 字节密钥，用于生成 5 位动态验证码 |
| `account_name` | 必填 | Steam 登录用户名（非昵称） |
| `steamid` | 必填 | 17 位 64 位 SteamID（如 `7656119...`）；`.maFile` 中可在 `Session.SteamID` 中提供，文件名为 `Steamguard-<steamid>` 时可自动提取 |
| `identity_secret` | 建议填写 | Base64 编码密钥，用于交易与市场确认；缺省时仅可看验证码，无法通过交易确认 |
| `revocation_code` | 可选 | 恢复码（如 `R12345`），用于界面查看与 Steam 原生恢复码页面显示 |
| `uri` | 可选 | `otpauth://totp/...` 链接；若提供，导入时会校验其中的 Base32 `secret` 是否与 `shared_secret` 一致；留空会自动生成 |
| `token_gid` | 可选 | 令牌 ID（十六进制字符串），Steam 内部 `GetTwoFactorID` 会读取 |
| `serial_number` | 可选 | 设备序列号字符串 |
| `server_time` | 可选 | Unix 秒时间戳（整数或字符串均可，写入 iOS Keychain 时会自动转为字符串） |
| `secret_1` | 可选 | Base64 编码辅助密钥 |
| `status` | 可选 | 整数 `1`，写入时默认填充为 `1` |

### JSON 示例

单账号示例（SDA `.maFile` / Android JSON）：

```json
{
  "steamid": "76561198012345678",
  "shared_secret": "REVNT19TVEVBTV9TRUNSRVRfMDE=",
  "serial_number": "100000000000000001",
  "revocation_code": "R48291",
  "uri": "otpauth://totp/Steam:player_one?secret=IRCU2T27KNKEKQKNL5JUKQ2SIVKF6MBR&issuer=Steam",
  "server_time": "1739500000",
  "account_name": "player_one",
  "token_gid": "1a2b3c4d5e6f7081",
  "identity_secret": "MTBfVEVSQ0VTX01BRVRTXzBPTUVk",
  "secret_1": "Hj8vHj8vHj8vHj8vHj8vHj8vHj8=",
  "status": 1
}
```

iOS 原生整包示例（一次导入/导出多个账号）：

```json
{
  "accounts": {
    "76561198012345678": {
      "shared_secret": "REVNT19TVEVBTV9TRUNSRVRfMDE=",
      "serial_number": "100000000000000001",
      "revocation_code": "R48291",
      "uri": "otpauth://totp/Steam:player_one?secret=IRCU2T27KNKEKQKNL5JUKQ2SIVKF6MBR&issuer=Steam",
      "server_time": "1739500000",
      "account_name": "player_one",
      "token_gid": "1a2b3c4d5e6f7081",
      "identity_secret": "MTBfVEVSQ0VTX01BRVRTXzBPTUVk",
      "secret_1": "Hj8vHj8vHj8vHj8vHj8vHj8vHj8=",
      "status": 1
    }
  }
}
```

## 安装

直接从 [Releases](https://github.com/starmoor/SteamGuardHelper/releases) 下载对应文件即可。

### 越狱设备（roothide / rootless）

- **roothide**（如 Dopamine roothide）：安装 `com.steamguard.helper_*_iphoneos-arm64e.deb`
- **rootless**（如 Dopamine / palera1n rootless）：安装 `com.steamguard.helper_*_iphoneos-arm64.deb`

安装后重启 Steam。如果越狱隐藏工具里屏蔽了 Steam，需允许其加载插件。

### 未越狱设备（IPA 重签注入）

`SteamGuardHelper.dylib` 不依赖 `CydiaSubstrate` 或 `ElleKit`，只链接系统框架，可直接注入脱壳后的 Steam IPA 重签使用：

1. 准备脱壳后的 iOS Steam `.ipa` 和 Releases 中的 `SteamGuardHelper.dylib`。
2. 使用注入/签名工具（`insert_dylib`、`optool`、Sideloadly、Esign、轻松签等）将 `SteamGuardHelper.dylib` 注入 `Steam Mobile.app`。
3. 用自己的证书重签并安装。

> 重签版如果修改了 Bundle ID 或签名 Team ID，其 Keychain 与 App Store 原版相互独立，不会互相覆盖。

## 从源码编译

### 方式一：直接编译 `.dylib`（不依赖 Theos）

源码为纯 Objective-C，不需要 Logos 预处理，也不依赖越狱框架。只要本机有 **macOS + Xcode**（含 iPhoneOS SDK），直接用 `clang` 即可编出 `SteamGuardHelper.dylib`：

```bash
xcrun -sdk iphoneos clang -arch arm64 -miphoneos-version-min=15.0 -fobjc-arc -dynamiclib -Isrc \
  -install_name @rpath/SteamGuardHelper.dylib \
  -framework UIKit -framework Foundation -framework CoreGraphics \
  -framework Security -framework QuartzCore -framework UniformTypeIdentifiers \
  src/Core/*.m src/UI/*.m src/Hook/*.m \
  -o SteamGuardHelper.dylib
```

如果没有安装完整 Xcode，只安装了 Command Line Tools 并自行下载了 `iPhoneOS*.sdk`，将 `xcrun -sdk iphoneos clang` 替换为 `clang -isysroot /path/to/iPhoneOS.sdk` 即可；如需 ad-hoc 签名可补跑 `ldid -S SteamGuardHelper.dylib`。

### 方式二：打包越狱 `.deb`（使用 Theos）

打包 `rootless` / `roothide` 格式的 `.deb` 需要 Theos，安装与配置见官方文档：<https://theos.dev/docs/>

```bash
# 同时构建 rootless deb、roothide deb 和 dylib（roothide 需准备 ~/theos-roothide）
./scripts/build.sh all

# 或单独构建
./scripts/build.sh rootless
./scripts/build.sh roothide
```

产物输出在 `dist/` 目录。

### 运行核心逻辑单元测试（macOS）

```bash
clang -fobjc-arc -Isrc -framework Foundation \
  src/Core/SGTOTPGenerator.m src/Core/SGTokenModel.m src/Core/SGTokenParser.m \
  tests/test_core.m -o tests/run_tests && ./tests/run_tests
```
