# SteamGuardHelper Architecture & Developer Guide

本文档面向后续开发者与 AI 维护者，用于快速建立代码心智模型、排查 Hook 冲突与执行构建/真机验证。

---

## 1. 进程与产物边界

本插件仅包含单个动态库产物，**全部代码运行在宿主 App 进程 `com.valvesoftware.Steam`（可执行文件 `Steam Mobile`）内部**，无 SpringBoard 组件、无独立 Daemon、无 PreferenceBundle。

| 产物 | 目标进程 / 安装方式 | 依赖约束 |
| --- | --- | --- |
| `SteamGuardHelper.dylib` | 注入 `com.valvesoftware.Steam`（IPA 重签侧载 / 打包进 `.deb`） | **仅链接系统框架**（`UIKit`、`Foundation`、`Security`、`QuartzCore`、`UniformTypeIdentifiers`），严禁依赖 `CydiaSubstrate` / `ElleKit` |
| `com.steamguard.helper_*_iphoneos-arm64.deb` | rootless 越狱设备 | `SteamGuardHelper.plist` 过滤 `com.valvesoftware.Steam` |
| `com.steamguard.helper_*_iphoneos-arm64e.deb` | roothide 越狱设备 | 同上 |

---

## 2. 模块定位表

```text
tweaks/steam/
├── Makefile                        # Theos 构建配置（arm64，iOS 15.0+）
├── control                         # Debian 包元数据
├── SteamGuardHelper.plist          # 注入过滤配置（仅 com.valvesoftware.Steam）
├── ARCHITECTURE.md                 # 本文件（架构地图、Hook 清单与硬红线）
├── README.md                       # 面向用户的双语使用说明与导入格式示例
├── scripts/
│   └── build.sh                    # 一键构建与单测（test / dylib / rootless / roothide / all）
├── tests/
│   └── test_core.m                 # macOS 本地核心逻辑单元测试（TOTP / Parser / Model）
└── src/
    ├── Hook/
    │   └── SGEntryInjector.{h,m}   # 构造器启动、Runtime Hook RCTViewComponentView、顶栏扫描与钥匙按钮注入、弹出管理面板
    ├── Core/
    │   ├── SGConstants.h           # 统一契约常量（Keychain / AsyncStorage / JSON 字段 / Hook 目标与标题白名单）
    │   ├── SGDiagnostics.{h,m}     # 统一 os_log 脱敏日志、Darwin 通知控制入口与运行时状态快照
    │   ├── SGKeychainStore.{h,m}   # 读写 iOS Steam 原生 Keychain（app:no-auth / SteamGuard_1）
    │   ├── SGAuthContextReader.{h,m} # 只读解析 React Native AsyncStorage（AuthContext_1）识别当前登录账号
    │   ├── SGTOTPGenerator.{h,m}   # 严格 Base64/Base32 编解码、HMAC-SHA1 Steam 5 位 TOTP、otpauth:// 解析
    │   ├── SGTokenModel.{h,m}      # 令牌数据模型、iOS Keychain 字典序列化、.maFile 序列化与恢复码遮罩
    │   └── SGTokenParser.{h,m}     # 三种导入格式识别（iOS 整包 / SDA .maFile / Android Steamguard）与字段校验
    └── UI/
        ├── SGManagerViewController.{h,m} # 令牌管理主界面（Hero 实时验证码卡片、恢复码、多账号列表、导出/删除）
        ├── SGAccountCell.{h,m}     # 多账号列表单元格视图（当前登录徽章与实时验证码）
        ├── SGImportViewController.{h,m}  # 导入界面（文件选择、粘贴、缺失字段补填、实时验证码校验预览）
        └── SGTheme.{h,m}           # Steam 风格深色配色、导航栏样式与 Toast
```

---

## 3. Hook 清单

- **目标 Bundle ID**：`com.valvesoftware.Steam`
- **入口方式**：`__attribute__((constructor)) static void SGHelperInit(void)`，不依赖 Logos / Substrate，改用 ObjC Runtime `method_setImplementation` 直接替换实例方法实现，以兼容无越狱 IPA 重签注入。

| 目标类 | 目标方法 | 替换函数 | 职责与触发条件 |
| --- | --- | --- | --- |
| `RCTViewComponentView` | `-didMoveToWindow` | `SG_RCTViewDidMoveToWindow` | 视图挂载到 window 后异步调用 `tryInjectEntryIntoGuardHeaderBar:`，在 Steam 令牌页顶栏右上角头像左侧插入钥匙按钮 |
| `RCTViewComponentView` | `-layoutSubviews` | `SG_RCTViewLayoutSubviews` | 对已注入按钮的顶栏容器，随布局刷新根据当前是否仍处于 Steam 令牌页切换 `btn.hidden` |

**顶栏匹配判定条件（`findGuardHeaderTitleViewIn:`）**：
1. 容器可见（`window != nil && !hidden && alpha >= 0.5`），宽度 `>= 280pt`，高度 `64–150pt`；
2. 紧贴屏幕顶部（转换到 window 坐标系后 `|x| <= 2pt && |y| <= 2pt`）；
3. 直接子视图中存在 `accessibilityLabel`（忽略大小写）等于 `"STEAM 令牌"` 或 `"STEAM GUARD"` 的标题视图，且水平居中（`|midX - w/2| < 40pt`）、`y >= 30pt`、`height ∈ [16, 40]pt`。

**潜在冲突面**：
- 若其他 tweak 同样使用 `method_setImplementation` 替换 `RCTViewComponentView` 的 `didMoveToWindow` / `layoutSubviews`，需注意调用原 IMP（本插件已保存并转发 `gOrigRCTViewDidMoveToWindow` / `gOrigRCTViewLayoutSubviews`）。
- 若 Steam 客户端升级 React Native 架构或更换导航栏实现导致类名不再是 `RCTViewComponentView`，Hook 会静默跳过（无崩溃，但入口按钮不会出现）。

---

## 4. 数据与通信边界

| 数据源 | 位置 / 标识符 | 权限 | 说明 |
| --- | --- | --- | --- |
| Steam 原生令牌存储 | Keychain `kSecClassGenericPassword`，`kSecAttrService = "app:no-auth"`，`kSecAttrAccount = kSecAttrGeneric = UTF8("SteamGuard_1")` | **读写** | 存储 JSON 字节流：`{"accounts": {"<steamid64>": {...}}}`；属性 `kSecAttrAccessibleAlwaysThisDeviceOnly` |
| Steam 登录态缓存 | `~/Library/Application Support/<bundleID>/RCTAsyncLocalStorage_V1/`（`manifest.json` 的 `AuthContext_1` 键或 MD5 文件 `404119f5befb232bffe7739f61e19c00`） | **只读** | 递归提取 `steamid` 与 `account_name`，仅用于在 UI 中置顶并标记「当前登录」徽章，绝不写回 |
| 导出临时文件 | `NSTemporaryDirectory()`（`<steamid>.maFile` / `SteamGuard_iOS_Backup.json`） | 读写 | 仅在用户点击分享导出时写入，交由 `UIActivityViewController` 分享 |
| 进程间通信 | 无 | — | 单进程运行；写入/删除 Keychain 后需冷重启 `Steam Mobile`，让 Steam JS 层重新从 Keychain 加载令牌 |

---

## 5. 构建、测试与部署命令

### 本地编译与单元测试（macOS）

```bash
# 一键运行核心逻辑单元测试（TOTP / Parser / Model）
./scripts/build.sh test

# 编译独立 arm64 dylib（用于 IPA 侧载，不依赖 Theos）
./scripts/build.sh dylib

# 编译越狱 deb 包（产物输出到 dist/）
./scripts/build.sh roothide   # 依赖 ~/theos-roothide
./scripts/build.sh rootless   # 依赖 ~/theos
./scripts/build.sh all        # rootless + roothide + dylib
```

### 真机部署与重启（越狱 SSH 示例）

```bash
# 以 roothide 为例，将 deb 推到设备安装并重启 Steam
scp dist/com.steamguard.helper_*_iphoneos-arm64e.deb root@<device-ip>:/tmp/
ssh root@<device-ip> "dpkg -i /tmp/com.steamguard.helper_*_iphoneos-arm64e.deb && killall 'Steam Mobile' || true"
```

---

### 真机诊断、观测与控制入口（AI 排障速查）

- **统一日志**（`os_log`，subsystem `com.steamguard.helper`，前缀 `[SGHelper]`，严格脱敏）：
  ```bash
  # 真机查看最近 5 分钟插件日志
  log show --last 5m --predicate 'subsystem == "com.steamguard.helper"' --style compact
  ```
- **Darwin 通知远程控制**（纯 CoreFoundation，越狱/侧载均可用）：
  - `com.steamguard.helper.diag.dump`：向 Steam 沙盒 `tmp/sghelper_diag.json` 写出脱敏状态快照（含 Hook 安装状态、顶栏候选视图及 `accessibilityLabel` 探测结果、Keychain 读写 `OSStatus` 与脱敏账号摘要、AuthContext 命中情况）。
  - `com.steamguard.helper.ui.open`：绕过顶栏按钮，直接从主线程拉起令牌管理面板。
  ```bash
  # 真机触发快照并读取（需在 Steam 运行时执行）
  notifyutil -p com.steamguard.helper.diag.dump && sleep 1
  cat /var/mobile/Containers/Data/Application/*/tmp/sghelper_diag.json
  # 远程拉起令牌管理面板
  notifyutil -p com.steamguard.helper.ui.open
  ```

---

## 6. 硬红线与暗坑

1. **严禁引入 CydiaSubstrate / ElleKit 依赖**：必须保持纯系统框架链接，否则未越狱 IPA 重签侧载会直接闪退。
2. **绝不传 `kSecAttrAccessGroup`**：`SGKeychainStore` 查询与写入 Keychain 时不得指定 `kSecAttrAccessGroup`，由系统自动解析宿主 App 的默认访问组；否则在原版 App Store Steam 与重签 IPA 之间会出现 `errSecMissingEntitlement`（`-34018`）或读不到原生条目。
3. **Keychain 字段类型强约束**：写入 `SteamGuard_1` 时，`server_time` 必须是 **JSON 字符串**（不能是数字），`status` 必须是 **整数 `1`**，`Session` 字段必须在写入前剥离（仅在导出 `.maFile` 时补回），避免污染 iOS Steam 原生解析。
4. **多语言顶栏匹配限制**：当前顶栏识别仅匹配 `"STEAM 令牌"` 与 `"STEAM GUARD"`，若用户将 Steam 切换为其他界面语言，钥匙按钮不会自动挂载。
5. **写入后必须冷重启生效**：Steam 前端在启动时将 Keychain 令牌缓存到 JS 运行时，仅修改 Keychain 不会刷新原生令牌页和交易确认，必须划掉后台重启（或触发 `exit(0)`）。
6. **密钥严格脱敏**：`shared_secret`、`identity_secret`、`secret_1`、`revocation_code`、`uri` 属于高敏凭证，任何日志或诊断输出均不得打印其明文。
