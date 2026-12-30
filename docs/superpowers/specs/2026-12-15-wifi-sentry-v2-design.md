# WiFi Sentry v2 设计（可配置文案与色调、项目更名、开源文档）

日期：2026-12-15
状态：待用户确认
前序设计：`2026-12-15-corp-wifi-warn-design.md`（v1，已实现）

## 1. 意图与原因

v1 是一个“命中公司 Wi‑Fi 时持续显示网络安全警告”的菜单栏工具。用户现在希望它更通用：**警告上显示的所有文案都可配置**，不一定用于网络安全提醒；可以维护多条文案（支持 `{WIFI_NAME}` 占位），每个受监控的 Wi‑Fi 绑定其中一条，并选择提醒的色调（不一定是红色）。

同时，项目要从临时的 `corp-wifi-warn` 正式更名为 **WiFi Sentry**，补齐开源所需的双语用户 README、开发文档、AGENTS.md 与合适截图，并让构建产物兼容 Intel 与 Apple Silicon。

## 2. 目标

- 文案库：设置界面可增删改多条文案；每条支持 `{WIFI_NAME}` 占位符。
- 每个受监控 Wi‑Fi 必须选择一条文案和一种色调。
- 警告显示内容 = 渲染后的文案（`{WIFI_NAME}` 替换为当前 SSID），不再有固定的“网络安全警告”标题和单独 SSID 行。
- 色调使用固定预设调色板，非任意取色器。
- 可选的“开放网络提醒”：连接到开放（无密码）网络时，用独立配置的文案与色调提醒；可配置是否把 WEP 也视为不安全。
- v1 配置自动迁移到 v2。
- 项目更名：目录、分支、Bundle ID、可执行文件、显示名、配置目录、文档同步更新。
- 构建产物为 x86_64 + arm64 通用二进制（默认）。
- 文档：`.gitignore`、`AGENTS.md`、`README.md`（中文，用户向）、`README_EN.md`（英文，用户向）、`DEVELOP.md`（中文，开发向），README 带虚构数据截图。
- 保持 v1 的全部安全约束与自动化测试通过。

## 3. 非目标

- 不做任意颜色取色器或每文案独立色调。
- 不做 UI 多语言（README 双语，界面仍为中文）。
- 不迁移旧配置目录（项目尚无真实用户）。
- 不重写 git 历史（现有提交的作者/提交者已是 `yanni4night`）。
- 不推送远端（用户自行设置 remote）。
- 不做应用公证或 App Store 分发。
- 不做完整的 Wi‑Fi 安全评估；OWE（无密码但加密的“增强开放网络”）不视为开放网络。

## 4. 反目标（出现即失败）

- 截图、文档或示例配置泄露真实 SSID、主机名、用户名等隐私。
- 警告中出现未替换的 `{WIFI_NAME}`、空文案或空白的警告主体。
- 删除文案后网络引用悬空，或警告因数据问题无法显示。
- 通用二进制只有一个架构，或 arm64 切片无法链接。
- 任一安全约束回退：网络请求 API、定位权限、shell、非系统依赖。
- 开放网络判定在未连接时显示，或把“安全类型未知”谎报为“开放/安全”。

## 5. 约束

- macOS 13+；Objective‑C + AppKit；`clang`；无第三方依赖。
- 不发起网络连接；不申请定位权限；不使用 shell；外部命令仅 `/usr/sbin/networksetup`。
- 配置 `~/Library/Application Support/WiFiSentry/config.json`，文件 `0600`、目录 `0700`。
- `LSUIElement=true`，无 Dock 图标。
- 界面中文；README 中英双语；DEVELOP.md 中文。
- 本机为 x86_64：arm64 只能交叉编译验证，无法在本机运行。

## 6. 方案与取舍

| 决策点 | 备选 | 选择与理由 |
|---|---|---|
| 文案组织 | 每网络内嵌文案 vs 文案库 + 引用 | **文案库 + 引用**：用户明确要“配置多条文案”，库可复用；代价是删除时要处理引用（见 §7） |
| 色调 | 任意取色器 vs 固定预设 | **固定预设**：警告必须保证白字可读性与深浅搭配，任意色难以保证对比度 |
| 警告文字构成 | 模板即全部文字 vs 保留固定标题 + SSID 行 | **模板即全部文字**：最通用，既能做安全提醒也能做普通提醒；SSID 由模板自行使用 `{WIFI_NAME}` |
| 架构 | 仅主机架构 vs 通用二进制 | **通用二进制**：开源分发需要覆盖 Intel 与 Apple Silicon；已在本机验证双架构可链接 |
| 历史作者 | 重写 vs 保留 | **保留**：`git log` 显示作者与提交者均已正确，重写只有风险没有收益 |

## 7. 数据模型（配置 v2）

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

规则：
- **`mode` 保持在顶层**（`banner` / `card` / `border`），与 v1 相同；迁移时保留 v1 的值，缺失或非法时回退 `banner`。
- **迁移**：`version == 1` 时，使用默认文案集（通用 + 开放网络两条），每个旧网络转为 `{ssid, 通用文案, red}`；保留 `mode`；保存为 v2。v1 的自定义 `message` 字段不迁移（其语义已被文案库取代）。
- **清洗**（加载时）：`messages` 去掉空文本与重复 id；为空时生成默认文案。`networks` 去掉空 SSID 与重复 SSID（保留首次出现的首尾空格）。`messageID` 不存在时回退到第一条文案；`tone` 非法时回退 `red`。
- **色调枚举**：`red`、`orange`、`amber`、`blue`、`purple`、`green`、`graphite`。每种色调定义强调色 + 深色背景，正文统一为高对比白字。建议色值：red `#FF453A`/`#2B0B0B`，orange `#FF9F0A`/`#2B1606`，amber `#FFD60A`/`#2B2306`，blue `#0A84FF`/`#06182B`，purple `#BF5AF2`/`#1E062B`，green `#30D158`/`#062B10`，graphite `#8E8E93`/`#1C1C1E`。
- **文案校验**：非空（非纯空白），长度 ≤200（`NSString.length`）。占位符替换：所有 `{WIFI_NAME}` → 当前 SSID；未知花括号原样保留；模板不含占位符时就不显示 SSID（用户的选择）。
- **至少一条文案**；正在被任何网络（或开放网络规则）使用的文案**不可删除**（UI 阻止并提示先修改引用方）。
- 新增网络默认使用第一条文案与 `red`。
- **开放网络规则**（`openNetwork`）：缺省或字段非法时使用默认值 `enabled = true`、`tone = amber`、`treatWEPAsInsecure = true`、`messageID = 第一条文案`。全新初始化（无配置文件）时默认文案集为两条：通用文案与开放网络专用文案（`CWDefaultOpenNetworkMessageText`），开放网络规则指向后者。默认开启，因为提醒风险网络正是本应用的用途；用户可关闭。
- **安全类型**：由 CoreWLAN 的 `CWInterface.security` 读取（公开 API，不需要定位授权），映射为：`None` → 开放；`WEP`/`DynamicWEP` → WEP；`OWE`/`OWE Transition` → OWE；WPA 系列 → WPA；WPA2 系列 → WPA2；WPA3/过渡 → WPA3；Enterprise 系列 → 企业级；其余 → 未知。
- **判定**：开放网络永远视为不安全；WEP 仅在 `treatWEPAsInsecure` 为真时视为不安全；OWE/WPA/WPA3/企业级/未知不触发该规则（未知只在状态区显示，不谎报为开放）。只在已连接时判定。
- **优先级**：SSID 名单中的条目优先于开放网络规则；未命中名单时才应用开放规则。
- **选择结果**：`(文案模板, 色调)`，模板随后按 §7 的 `{WIFI_NAME}` 规则渲染。

## 8. 界面变化

设置窗口（5 个 tab：`状态` / `文案` / `Wi-Fi` / `显示与启动` / `关于`）：
- `状态`：当前网络、安全类型、命中结果、异常原因与 `重试`。
- `文案`：文案列表 + `添加` / `编辑` / `删除`；新增与编辑在多行弹窗（sheet）中完成：200 字上限、`{WIFI_NAME}` 说明、实时计数，保存按钮仅在内容合法时可用；使用中的文案删除被阻止。
- `Wi-Fi`：受监控网络每行 = SSID 标签 + 文案下拉 + 色调下拉（含色块）+ `删除`；添加网络；开放网络提醒区（开关、文案、色调、WEP 复选）。
- `显示与启动`：三种警告样式选择、登录时自动启动、隐私说明。
- `关于`：应用图标、名称、版本与构建号（来自 Info.plist）、系统要求、许可证与版权、打开配置文件夹。
- 状态区在已连接时显示当前网络安全类型（开放 / WEP / OWE / WPA2 / 企业级 / 未知等）。

警告覆盖层（三种样式一致）：
- 主文本 = 渲染后的文案；不再显示固定标题与独立 SSID 行。
- 色调决定图标、描边/强调条、背景深色底；正文白色。
- 背景为半透明深色（约 70% 不透明度），能看清背后内容。
- 鼠标悬停时覆盖层进一步淡化（窗口不透明度约 30%）以便透视，离开后恢复；悬停通过轮询全局鼠标位置检测（覆盖层点击穿透，收不到鼠标事件）。
- 屏幕描边模式：正常桌面下沿 `visibleFrame`（避开菜单栏和 Dock）；检测到别的应用窗口全屏覆盖本屏时（`CGWindowList` 中存在铺满整屏的 layer 0 窗口），改沿整块 `screen.frame` 绘制，贴到物理屏幕边缘不留空隙。描边约 6pt 实色 + 10pt 渐变光晕；鼠标进入描边边缘约 48pt 的区域或移到顶部警示牌时，描边额外淡化（约 15%），不遮挡窗口边缘的拖拽与缩放；警示牌本身保持可读。
- 图标仍为警告三角（通用提醒语义），颜色随色调。

## 9. 更名

| 项目 | 旧 | 新 |
|---|---|---|
| 目录 | `corp-wifi-warn` | `wifi-sentry` |
| 分支 | `feature/corp-wifi-warn` | `feature/wifi-sentry` |
| Bundle ID | `com.example.CorpWiFiWarn` | `com.yanni4night.WiFiSentry` |
| 可执行文件 / CFBundleName | `CorpWiFiWarn` | `WiFiSentry` |
| 显示名 | `WiFi 警示` | `WiFi 哨兵` |
| 配置目录 | `~/Library/Application Support/CorpWiFiWarn` | `~/Library/Application Support/WiFiSentry` |

显示名改为“WiFi 哨兵”与英文名对齐，是我的决定，可被推翻。目录改名后需把当前会话工作目录切到新路径。

## 10. 通用二进制

- Makefile：`ARCHS ?= x86_64 arm64`，编译时对每个架构追加 `-arch`；`make build` 默认产出 fat binary。
- `lipo -info` 应显示 `x86_64 arm64`；`codesign` 对 fat binary 有效。
- `make test` 只用宿主架构编译运行（测试无需通用）。
- 已验证：本机用当前源码双架构链接成功；arm64 切片无法在本机运行，只能保证编译链接通过与 macOS 13 支持范围。
- 体积约为单架构的两倍，可接受。

## 11. 文档

- `.gitignore`：`build/`、`dist/`、`.DS_Store`、`.superpowers/`、`*.dSYM`、`.vscode/`、`.idea/`、`xcuserdata/`。
- `LICENSE`：MIT（用户决定），版权行 `Copyright (c) 2026 yanni4night`；README 中英双语各含“许可证”小节。
- `AGENTS.md`（中文）：项目定位、构建/测试命令、代码约定、禁止事项（网络 API、定位、shell、第三方依赖）、文档索引。
- `README.md`（中文，用户向）：简介、截图、安装/构建、使用（名单、文案、色调、登录项）、隐私与安全、已知限制。
- `README_EN.md`（英文，用户向）：同上英文版。
- `DEVELOP.md`（中文，开发向）：架构与文件职责、配置模型、构建与通用二进制、测试、截图生成、发布、SDD 设计/计划索引、贡献约定。
- **截图**：`make screenshots` 用离屏渲染工具（`tools/screenshots.m`）以虚构数据生成，保存到 `docs/images/`；虚构 SSID 固定为 `Studio-WiFi`，绝不读取真实网络。截图至少覆盖：三种警告样式（含非红色调）、设置窗口文案区与网络区。工具不进入应用产物。

## 12. Git 历史与远端

- 现有 16 个提交的 author 与 committer 均为 `yanni4night`，本地与全局配置一致：无需重写历史。
- 不设置、不推送远端；用户自行配置。

## 13. 验证

- `make test` 全绿（含新增的配置迁移/清洗、文案渲染、色调映射、安全类型判定与警告选择测试）。
- `make build` 后 `lipo -info` 显示双架构；`codesign` 有效。
- 手动：v1→v2 迁移、文案增删改、使用中文案删除被阻止、每个网络文案/色调即时生效、开放网络规则开关与选择、三种样式 × 多色调显示、多显示器覆盖。
- `make screenshots` 生成的图片人工检查：不含真实 SSID/主机信息。
- 安全审计重跑（无网络 API、无 shell、无定位、Info.plist 无隐私键）。
- 视觉与交互项（全屏、Mission Control、点击穿透、登录项批准）仍需人工验收。

## 14. 留给实现者的决定

- 设置窗口具体布局、控件间距与色调色值的最终微调。
- 截图工具的具体渲染方式与图片尺寸。
- README/AGENTS/DEVELOP 的具体措辞与章节顺序。
- 迁移实现的细节（例如是否在加载时立即回写 v2）。
- 其余未提及的实现细节，以最小复杂度为准。
