# WiFi 警示（CorpWiFiWarn）

常驻菜单栏的 macOS 小工具：持续检测当前连接的 Wi‑Fi，当网络名命中你维护的受监控名单时，在所有屏幕上显示一条无法忽略、也不会自动消失的网络安全警告。

## 功能

- **三种警告样式**，可在设置中即时切换，无需重启：
  1. 顶部警示条（默认）——每块屏幕可用区域顶部一条常驻警示条；
  2. 悬浮警示卡片——每块屏幕右上角的悬浮卡片；
  3. 屏幕描边 + 警示牌——屏幕四周红色描边，顶部居中警示牌。
- **受监控的 Wi‑Fi 名单**：可手动输入或“添加当前网络”，每行可删除；精确匹配、区分大小写。名单为空时不显示警告。
- 警告**没有关闭按钮**，点击穿透、不抢焦点，却始终置顶；离开命中网络、删除名单项或关闭 Wi‑Fi 后自动消失。
- **自定义警示语**（最多 120 字；空白内容会被拒绝并保留上一个有效值）。
- **菜单栏状态与设置窗口**：命中、未命中、未配置、Wi‑Fi 关闭、无法读取名称各有明确状态；异常状态不会被当作“安全”。
- **登录时自动启动**开关（依赖系统登录项机制，见下文）。

## 系统要求

- macOS 13 或更高版本（登录项使用 `SMAppService`）。
- 命令行工具（Command Line Tools 中的 `clang`）即可构建；无需完整 Xcode，无第三方依赖。

## 构建与运行

```bash
make build    # 编译并打包 dist/CorpWiFiWarn.app（ad-hoc 签名）
make run      # 构建并打开应用
make test     # 编译并运行核心逻辑测试，期望输出 ALL TESTS PASSED
make install  # 构建并复制到 /Applications，然后打开
make clean    # 删除 build/ 与 dist/
```

首次启动（无配置文件或名单为空）会自动打开设置窗口；之后从菜单栏“设置…”打开。

## 配置与数据位置

- 配置文件：`~/Library/Application Support/CorpWiFiWarn/config.json`
- 权限：目录 `0700`、文件 `0600`，仅当前用户可读写；写入为原子写。
- 内容：`version`、`networks`（受监控 SSID 列表）、`mode`（`banner` / `card` / `border`）、`message`（警示语）。
- 配置损坏时不会静默覆盖：原文件先备份为 `config.json.corrupt-<时间戳>`，应用回退默认值并弹窗提示。
- 所有修改即时保存，没有“保存/应用”按钮；删除该文件相当于恢复默认设置。

## 隐私与安全

- **不联网**：应用代码不发起任何网络请求，无遥测、无更新检查、无第三方依赖。
- **审计提示**：读取 Wi‑Fi 接口时，Apple 的 CoreWLAN 框架会在进程内创建一个未绑定的 UDP 套接字（`lsof` 显示为 `UDP *:*`，无本地地址、端口或对端）；应用代码本身不创建套接字、不发起任何出站连接，该套接字是框架行为，其他系统进程中也存在。
- **不申请定位权限**：不链接 CoreLocation，`Info.plist` 不包含定位用途说明；同样不申请屏幕录制、辅助功能、输入监控、麦克风或相机权限。
- **不读取屏幕内容、键盘输入、浏览器数据或钥匙串。**
- **不使用 shell**：仅在需要时通过 `NSTask` 以固定绝对路径执行 `/usr/sbin/networksetup -getairportnetwork <接口名>` 读取当前 Wi‑Fi 名称；接口名必须匹配 `^[a-z]+[0-9]+$`，参数直接传递，不存在命令注入。
- 只读取系统网络状态，不修改网络设置、不自动断网。
- `LSUIElement = true`（无 Dock 图标），不安装后台守护进程或系统扩展。

## 已知边界

- 本应用**只是持续的视觉提醒**：不做 VPN、防火墙、流量审计或 Wi‑Fi 加密强度检测，也不会阻止数据泄露或自动断网。
- **退出应用后警告立即消失**（本地普通应用的固有边界）；登录项只能降低忘记启动的概率。
- **登录项依赖系统 `SMAppService`**：注册后系统通常将其标记为“需要批准”，必须在“系统设置 > 通用 > 登录项”中允许后才会真正自启；未批准时开关不会显示为已启用。建议先 `make install` 安装到 `/Applications` 再启用登录项。
- 应用为 ad-hoc 签名、未经公证；在其他 Mac 上首次打开可能被 Gatekeeper 拦截，需要在系统设置中允许或右键打开。
- 精确匹配：SSID 的大小写、首尾空格都必须与名单一致。
- 无法读取 Wi‑Fi 名称（`networksetup` 不可用、解析失败等）时，菜单栏与设置窗口会显示异常原因，而不是显示“正常”。
- **多显示器**：代码为每块已连接显示器各创建一份覆盖层，本机连接了两块显示器，窗口级检查确认每屏各有一份（三种样式均如此）。全屏应用、切换桌面、Mission Control、点击穿透、多屏排列等**视觉效果尚未人工验收**。
- 当前产物为本机架构（x86_64）的可执行文件，不是通用二进制。

## 登录项说明

在设置窗口或菜单中打开“登录时自动启动”后：

- 若系统直接允许，开关保持开启；
- 若系统要求批准（常见情况），应用会弹窗说明并可直接跳转“系统设置 > 通用 > 登录项”；
- 批准之前应用不会自启，开关会显示为“待批准”（混合态）并给出提示。

## 验证情况

- `make test` 覆盖：SSID 精确匹配（大小写、空格、空名单、重复添加）、状态判定、文案校验、模式序列化、配置读写与权限、损坏配置备份、`networksetup` 输出解析、登录项状态映射。

### 安全审计（可复现）

构建并运行应用后，可用以下命令核对“不联网、不申请敏感权限”的说法：

```bash
# 1) 运行中的进程没有任何出站连接或监听端口
pgrep -x CorpWiFiWarn
lsof -a -p <pid> -i
# 期望：最多只有一个未绑定的 UDP 套接字（`UDP *:*`，无本地地址、端口或对端），
# 由 Apple 的 CoreWLAN 框架在读取 Wi-Fi 接口时创建；没有 ESTABLISHED / LISTEN 条目。

# 2) 源码中没有联网 API，也没有拼接 shell 命令
grep -rnE 'NSURLSession|NSURLConnection|CFStream|CFSocket|socket\(|curl|wget' src
# 期望：无输出。
grep -rn 'NSTask' src
# 期望：仅 CWWiFiProbe.m 中以固定绝对路径执行 /usr/sbin/networksetup。

# 3) 签名与 Info.plist
codesign -dv dist/CorpWiFiWarn.app
# 期望：Signature=adhoc（ad-hoc 签名、未公证）。
plutil -p dist/CorpWiFiWarn.app/Contents/Info.plist
# 期望：LSUIElement => 1；不含 NSLocationUsageDescription、
# NSCameraUsageDescription、NSMicrophoneUsageDescription 等权限说明。
```

视觉与交互走查（全屏、Mission Control、多显示器、点击穿透）需由人工完成，本文档不声称已完成。
