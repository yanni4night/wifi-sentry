# DEVELOP.md

WiFi Sentry（WiFi 哨兵）的开发与构建指南：架构、配置模型、构建、测试、截图、发布与文档索引。

用户文档见 [README.md](README.md) 与 [README_EN.md](README_EN.md)。

## 技术栈

- Objective‑C + AppKit（纯代码 UI，不使用 Storyboard/XIB），ARC。
- 系统框架：Foundation、AppKit、CoreWLAN、ServiceManagement。
- `clang` + GNU make；无第三方依赖，不使用 Swift。
- 自建 Objective‑C 测试运行器（不依赖 XCTest 或完整 Xcode）。
- 目标平台：macOS 13+；开发机为 macOS 14.8.9（Intel x86_64）。

## 目录结构

```
.
├── Makefile              构建、测试、截图、安装目标
├── Info.plist            Bundle 身份与 LSUIElement 等元数据
├── src/                  应用与纯逻辑源码
├── resources/            应用图标源文件与生成的 AppIcon.icns
├── tests/                自建测试运行器与测试套件
├── tools/screenshots.m   文档截图的离屏渲染工具（不进入应用产物）
├── docs/images/          README 使用的虚构数据截图
├── docs/superpowers/     SDD 设计文档与实施计划（v1、v2）
├── AGENTS.md             agent/协作者约定
├── README.md / README_EN.md / DEVELOP.md
└── LICENSE               MIT
```

`build/` 与 `dist/` 是构建产物，已被 `.gitignore` 忽略。

## 架构与文件职责

整体是单进程菜单栏应用：`AppDelegate` 装配各组件；`CWWiFiMonitor` 周期轮询 Wi‑Fi 状态；`CWSelectWarning` 等纯函数在 `CWDecision` 中决定“显示哪条文案、什么色调”；`CWConfigStore` 负责配置持久化；`CWOverlayController` 与三个视图把结果画到每块屏幕上；`CWSettingsWindowController` 与 `CWMessageEditorView` 提供设置界面；`CWStatusItemController` 管理菜单栏；`CWLoginItemManager` 封装系统登录项。

| 文件 | 职责 |
|---|---|
| `src/main.m` | 进程入口：创建 `NSApplication`（Accessory 激活策略），安装最小 Edit 菜单以支持设置窗口的撤销/复制/粘贴快捷键，运行 `AppDelegate`。 |
| `src/AppDelegate.h` | 应用委托声明。 |
| `src/AppDelegate.m` | 应用装配与协调：配置目录、监视器、覆盖层、菜单栏、设置窗口、登录项；把 Wi‑Fi 状态转换为警告选择并刷新 UI；处理登录项切换与批准指引；用 `NSProcessInfo` activity 禁用 App Nap，保证轮询与悬停计时器不被系统合并。 |
| `src/CWDecision.h` | 纯逻辑数据模型与规则声明：Wi‑Fi 状态、安全类型、文案/网络条目/开放网络规则、警告选择、色调与模式序列化。 |
| `src/CWDecision.m` | 上述规则的实现：`networksetup` 输出解析、SSID 精确匹配、`{WIFI_NAME}` 渲染、文案校验、安全类型分类、警告选择、模型相等性。 |
| `src/CWConfigStore.h` | 配置对象 `CWConfig` 与持久化接口声明。 |
| `src/CWConfigStore.m` | 配置 v2 的加载、清洗、v1 迁移、原子保存与权限设置；损坏文件的备份与警告。 |
| `src/CWWiFiProbe.h` | Wi‑Fi 探测协议 `CWWiFiProbe` 与系统实现声明。 |
| `src/CWWiFiProbe.m` | 系统探测：CoreWLAN 读取接口、电源与安全类型；经固定路径 `/usr/sbin/networksetup` 读取 SSID（接口名白名单校验）。 |
| `src/CWWiFiMonitor.h` | 轮询监视器与委托协议声明。 |
| `src/CWWiFiMonitor.m` | 每 2 秒轮询（默认，可在系统唤醒时立即检查），组装 `CWWiFiState`，仅在状态变化时通知委托。 |
| `src/CWOverlayController.h` | 覆盖层控制接口声明。 |
| `src/CWOverlayController.m` | 为每块屏幕创建置顶、无边框、点击穿透的 `NSPanel`，按模式装配 banner/card/border 视图；屏幕参数变化时重建；轮询全局鼠标位置实现悬停淡化（面板收不到鼠标事件）。 |
| `src/CWBannerView.h` | 顶部警示条视图声明。 |
| `src/CWBannerView.m` | 顶部警示条绘制：警告图标 + 渲染后的文案，配色来自色调。 |
| `src/CWCardView.h` | 悬浮卡片视图声明（含发光外边距）。 |
| `src/CWCardView.m` | 悬浮卡片绘制：圆角、描边、发光阴影，配色来自色调。 |
| `src/CWBorderView.h` | 屏幕描边 + 警示牌视图声明。 |
| `src/CWBorderView.m` | 沿 `visibleFrame` 绘制约 6pt 描边、向内渐变光晕与顶部居中警示牌；检测到本屏被全屏应用覆盖时改沿整块 `screen.frame` 绘制；鼠标靠近屏幕边缘时淡化描边（`peeking`），避免遮挡窗口边缘操作。 |
| `src/CWToneStyle.h` | 色调样式接口声明。 |
| `src/CWToneStyle.m` | 七种色调的强调色、深色背景、中文名与 12×12 菜单色块（配色的唯一来源）。 |
| `src/CWMessageEditorView.h` | 文案库编辑器接口声明。 |
| `src/CWMessageEditorView.m` | 文案列表、添加/编辑/删除；新增与编辑在弹窗中进行，含 200 字限制、空白校验与“使用中不可删除”提示。 |
| `src/CWSettingsWindowController.h` | 设置窗口接口与委托声明。 |
| `src/CWSettingsWindowController.m` | 设置窗口（5 个 tab：状态、文案、Wi‑Fi、显示与启动、关于）；修改即时保存，失败回滚。 |
| `src/CWStatusItemController.h` | 菜单栏控制器接口与委托声明。 |
| `src/CWStatusItemController.m` | 菜单栏图标（随状态变化）与菜单（状态行、设置、登录项、退出）；登录项以混合态表示“等待批准”。 |
| `src/CWLoginItemManager.h` | 登录项状态/动作枚举、管理器接口与 `SMAppService` 状态归一化函数。 |
| `src/CWLoginItemManager.m` | 基于 `SMAppService.mainAppService` 的注册/注销；把系统状态映射为未注册/已启用/待批准。 |

### 运行流程

1. `main` 创建 Accessory 应用与 `AppDelegate`。
2. `AppDelegate` 读取配置（`CWConfigStore`），创建菜单栏、设置窗口、覆盖层与监视器，启动监视器。
3. `CWWiFiMonitor` 轮询 `CWWiFiProbe`，得到 `CWWiFiState`（连接状态、SSID、安全类型、说明），仅在变化时回调。
4. `AppDelegate refreshUI` 调用 `CWSelectWarning`：先查 SSID 名单，再查开放网络规则；命中后用 `CWRenderMessage` 渲染 `{WIFI_NAME}`，交给 `CWOverlayController` 显示，并更新菜单栏/设置窗口状态。
5. 设置窗口的每次修改都经 `CWConfigStore saveConfig:` 立即落盘，成功后通过委托回到 `AppDelegate` 刷新覆盖层。

## 配置 v2 模型

配置文件：`~/Library/Application Support/WiFiSentry/config.json`（目录 `0700`、文件 `0600`，原子写）。

```json
{
  "version": 2,
  "mode": "banner",
  "messages": [
    { "id": "6F1C2A9E-4B1D-4A55-9B0E-2D0C3A1B5E77",
      "text": "当前网络 {WIFI_NAME}：请勿登录个人账号、传输敏感资料或进行敏感操作。" }
  ],
  "networks": [
    { "ssid": "Studio-WiFi", "messageID": "6F1C2A9E-4B1D-4A55-9B0E-2D0C3A1B5E77", "tone": "red" }
  ],
  "openNetwork": {
    "enabled": true,
    "messageID": "6F1C2A9E-4B1D-4A55-9B0E-2D0C3A1B5E77",
    "tone": "amber",
    "treatWEPAsInsecure": true
  }
}
```

（示例中的 SSID 为虚构值。）

| 字段 | 说明 |
|---|---|
| `version` | 配置版本；缺失或 ≤1 视为 v1 并迁移，≥2 按 v2 读取。 |
| `mode` | 覆盖层样式：`banner` / `card` / `border`；缺失或非法回退 `banner`。 |
| `messages` | 文案库，元素为 `{id, text}`；`id` 非空且唯一，`text` 非纯空白且 ≤200 字符（`NSString.length`）。 |
| `networks` | 受监控网络，元素为 `{ssid, messageID, tone}`；`ssid` 非空且唯一，`messageID` 必须指向存在的文案，`tone` 为七种预设之一。 |
| `openNetwork` | 开放网络规则：`enabled`、`messageID`、`tone`、`treatWEPAsInsecure`。 |

### 加载与清洗规则

- 文件不存在 → 默认配置（一条默认文案、空网络、开放规则默认开启、`banner`）。
- JSON 非法、根不是字典、`messages`/`networks` 存在但不是数组 → 损坏流程：备份为 `config.json.corrupt-<yyyyMMdd-HHmmss>`（重名时追加序号）、给出警告、返回默认配置。备份失败时保留原文件并说明原因。
- **v2（`version >= 2`）**：
  - `messages`：丢弃非字典项、空 `id`、非法 `text`、重复 `id`（保留第一个）；清洗后为空则生成一条默认文案。
  - `networks`：丢弃非字典项、空 SSID、重复 SSID（保留第一个，SSID 保留首尾空格）；`messageID` 缺失或不存在 → 第一条文案；`tone` 非法 → `red`。
  - `openNetwork`：缺失或非字典 → 默认规则（开启、`amber`、WEP 视为不安全、第一条文案）；布尔字段必须是真正的 JSON 布尔，否则用默认值；`tone` 非法 → `amber`；`messageID` 不存在 → 第一条文案。
- **v1 迁移**（`version` 缺失或 ≤1）：`networks` 必须是字符串数组（否则按损坏处理）；创建一条默认文案；每个旧 SSID 转为 `{ssid, 默认文案 id, red}`，丢弃空串和重复项；保留旧 `mode`；忽略旧的 `message` 字段。迁移成功后立即尽力写回 v2（写失败不影响内存结果，也不弹损坏警告）。
- 安全相关状态：Unavailable / Wi‑Fi 关闭 / 未连接绝不显示为“安全”。

### 保存规则

- 写入 `version: 2`、`mode` 字符串、`messages`、`networks`、`openNetwork`。
- 先创建目录并设为 `0700`，`NSDataWritingAtomic` 写文件，再把文件权限设为 `0600`；失败通过 `NSError` 返回（`CWConfigStoreErrorDomain`）。

## 构建

```bash
make build      # 应用通用二进制 + Info.plist + 图标 + ad-hoc 签名 → dist/WiFiSentry.app
make run        # build 后 open
make install    # build 后复制到 /Applications 并打开
make icon       # 从 resources/AppIcon-1024.png 重新生成 AppIcon.icns
make clean      # 删除 build/ 与 dist/
```

Makefile 关键变量：

```makefile
ARCHS ?= x86_64 arm64
ARCH_FLAGS := $(foreach arch,$(ARCHS),-arch $(arch))
```

- 应用目标使用 `$(ARCH_FLAGS)`，默认产出 x86_64 + arm64 的 fat binary。
- 测试目标只按宿主架构编译运行，不做交叉编译。
- `codesign --force --sign -` 做 ad-hoc 签名（见 `Makefile`）。
- 只想构建单一架构时可覆盖变量，例如 `make build ARCHS=arm64`。

检查架构：

```bash
lipo -info "dist/WiFiSentry.app/Contents/MacOS/WiFiSentry"
# 期望：... are: x86_64 arm64
```

注意：开发机为 Intel（x86_64），arm64 切片只能验证交叉编译与链接成功，不能在本机运行；macOS 13 是 `-mmacosx-version-min=13.0` 的最低支持版本。

## 测试

运行：

```bash
make test
# 期望最后一行：ALL TESTS PASSED
```

### 测试运行器

- `tests/CWTestRunner.m` 是入口：依次调用 `CWRunDecisionTests()`、`CWRunConfigStoreTests()`、`CWRunWiFiMonitorTests()`、`CWRunLoginItemTests()`，最后根据失败数打印 `ALL TESTS PASSED` 或 `N TEST(S) FAILED`。
- `tests/CWTestSupport.h/.m` 提供断言宏 `CWAssertTrue`、`CWAssertEqualObjects`、`CWAssertEqualIntegers` 与失败计数；断言失败会打印文件/行号而不中断后续测试。
- `tests/CWTestSuites.h` 声明四个套件入口。

### 测试清单

| 套件 | 覆盖内容 |
|---|---|
| `tests/CWTestDecision.m` | `networksetup` 输出解析（连接、旧 AirPort 前缀、空 SSID、未关联、无法识别、空输出）、SSID 中的空格/Unicode/大小写、`{WIFI_NAME}` 渲染（含特殊字符与不递归）、文案校验、色调往返、SSID 精确匹配、网络条目增删、模型相等性、文案查找、安全类型分类、警告选择（名单优先于开放规则）、开放规则只在连接时生效、模式序列化。 |
| `tests/CWTestConfigStore.m` | 缺失配置默认值、v1 迁移与写回、v2 清洗（文案/网络）、空文案库补默认、往返与 `0600`/`0700` 权限、非法模式回退、损坏 JSON 备份、错误 `networks` 类型、开放规则默认值与往返、开放规则文案回退。 |
| `tests/CWTestWiFiMonitor.m` | 已连接状态、关闭 Wi‑Fi 清空 SSID、无接口、读取失败、仅在状态变化时通知、状态携带安全类型、安全类型变化触发通知。 |
| `tests/CWTestLoginItem.m` | `SMAppService` 状态 → 应用状态、状态 → 点击动作（注册/注销/给出批准指引）、未知状态视为未注册。 |

### 如何新增测试

1. 在对应套件文件（或新建套件文件）中写一个 `static void testXxx(void)`。
2. 使用 `CWAssert*` 宏断言。
3. 在同一个文件的 `CWRunXxxTests()` 中调用它。新套件文件放在 `tests/` 会被 Makefile 的 `TEST_SOURCES` wildcard 自动收集，但仍需在 `CWTestSuites.h` 声明入口并在 `CWTestRunner.m` 调用；若测试新的 `src/` 模块，要把该模块的 `.m` 加入 `TEST_SOURCES`。
4. 运行 `make test`，确认输出 `ALL TESTS PASSED`。

纯逻辑（`CWDecision`、`CWConfigStore`、`CWWiFiMonitor`、`CWLoginItemManager`）应保持可测试，UI 逻辑尽量薄。

## 截图

```bash
make screenshots
# 生成 docs/images/banner-red.png、banner-blue.png、card-amber.png、
#      card-purple.png、border-green.png、border-graphite.png、
#      settings-messages.png、settings-networks.png
```

- `tools/screenshots.m` 链接视图、设置窗口与纯逻辑源码（`CWDecision`、`CWToneStyle`、`CWBannerView`、`CWCardView`、`CWBorderView`、`CWMessageEditorView`、`CWSettingsWindowController`、`CWConfigStore`、`CWLoginItemManager`），**不链接**探测、监视或 `AppDelegate`。设置窗口截图把 `CWConfigStore` 指向临时目录里的演示配置，并显式覆盖登录项显示状态，绝不读取真实配置路径或 SSID。
- 固定虚构数据：SSID `Studio-WiFi`（设置窗口另含 `Office-Lab`），演示文案 `当前网络 {WIFI_NAME}：这是用于文档演示的提醒文案。`。
- 用 `bitmapImageRepForCachingDisplayInRect:` + `cacheDisplayInRect:toBitmapImageRep:` 离屏渲染为 PNG。
- 约定：**只允许虚构数据**；新增截图时在 `tools/screenshots.m` 的 `main` 中追加调用并提交图片，同时在 README 中引用。截图工具不进入应用产物。

## 代码风格

- Objective‑C + ARC，纯代码 AppKit UI；不使用 Storyboard/XIB/Swift。
- 界面文案用中文；代码标识符、注释中的技术名词用英文。
- 纯逻辑放 `CWDecision` / `CWConfigStore` 并配测试；UI 放对应的 controller/view。
- 遵循现有命名（`CW` 前缀）与文件组织；新增 `.m` 会被 `src/*.m` wildcard 自动纳入构建。
- 只用系统框架；禁止网络 API、定位权限、shell 与非固定路径的外部命令。
- `-Wall -Wextra` 下保持无警告。
- 不要提交 `build/`、`dist/`、`.DS_Store` 或 `.superpowers/`（见 `.gitignore`）。

## 提交约定

- 使用 Conventional Commits 风格的前缀，英文祈使句主题：`feat:`、`fix:`、`docs:`、`build:`、`refactor:`、`chore:`（与现有历史一致）。
- 每个任务/主题一个提交，保持可编译、可测试。
- 提交前至少运行 `make build && make test`；文档或截图变更再运行 `make screenshots` 并检查图片。
- 不要在提交中包含真实 SSID、主机名、用户名或任何个人数据。
- 不推送远端：remote 由用户自行配置。

## 发布说明

- 版本信息在 `Info.plist`：`CFBundleShortVersionString` 为 `1.0.1`，`CFBundleVersion` 为 `2`；发布新版本时两者一起更新。
- 产物：`dist/WiFiSentry.app`，通用二进制（x86_64 + arm64），ad-hoc 签名、未公证。
- 安装：`make install`（复制到 `/Applications`）；登录项通常需要在“系统设置 > 通用 > 登录项”中批准。
- 发布前检查清单：
  1. `make clean && make build && make test`；
  2. `lipo -info` 显示双架构；
  3. `codesign -dv dist/WiFiSentry.app` 显示 adhoc；
  4. `plutil -p dist/WiFiSentry.app/Contents/Info.plist` 无隐私用途键；
  5. 若 UI 有变化，`make screenshots` 并人工检查图片不含真实信息；
  6. 人工走查三种样式 × 多种色调、多显示器、全屏、Mission Control、点击穿透与登录项批准。
- 已知发布边界：Gatekeeper 可能拦截首次打开；arm64 切片未在 Intel 开发机上运行；视觉验收需人工完成。

## 设计文档与计划索引

SDD 文档位于 `docs/superpowers/`：

| 版本 | 设计文档 | 实施计划 |
|---|---|---|
| v1（CorpWiFiWarn） | [`specs/2026-12-15-corp-wifi-warn-design.md`](docs/superpowers/specs/2026-12-15-corp-wifi-warn-design.md) | [`plans/2026-12-15-corp-wifi-warn.md`](docs/superpowers/plans/2026-12-15-corp-wifi-warn.md) |
| v2（WiFi Sentry） | [`specs/2026-12-15-wifi-sentry-v2-design.md`](docs/superpowers/specs/2026-12-15-wifi-sentry-v2-design.md) | [`plans/2026-12-15-wifi-sentry-v2.md`](docs/superpowers/plans/2026-12-15-wifi-sentry-v2.md) |

- v1：最初的菜单栏 Wi‑Fi 安全警告应用（三种覆盖样式、名单、可编辑警示语、登录项）。
- v2：文案库与 `{WIFI_NAME}`、每网络文案/色调、七种色调、开放网络提醒、配置 v2 迁移、项目更名、通用二进制、截图与开源文档。

执行中的 SDD 工作目录（任务简报、报告）位于 `.superpowers/sdd/`，已被 `.gitignore` 忽略。

## 贡献约定

- 先读 `AGENTS.md`、相关设计文档与计划，再改代码。
- 不得引入网络请求、定位权限、shell 调用或第三方依赖；SSID 只能经 `/usr/sbin/networksetup` 读取。
- 纯逻辑变更必须附带测试；UI 变更至少 `make build` 无警告并运行验证。
- 文档（README 中文/英文、DEVELOP）与行为同步更新。
- 不提交真实网络信息与构建产物。

## 已知限制

- 仅视觉提醒：不做 VPN、防火墙、流量审计或加密强度检测，不会自动断网。
- 退出应用后警告立即消失；登录项只能降低忘记启动的概率。
- ad-hoc 签名、未公证：Gatekeeper 可能拦截首次打开。
- 全屏、Mission Control、点击穿透、多显示器排列与登录项批准仍需人工验收。
- 开放网络规则由单元测试覆盖，真实开放网络未实际连接验证。
- Intel 开发机无法运行 arm64 切片，只能交叉编译验证。
