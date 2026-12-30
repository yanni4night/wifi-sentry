# WiFi Sentry（WiFi 哨兵）

常驻菜单栏的 macOS 小工具：当你连接到受监控的 Wi‑Fi，或连接到开放/不安全的 Wi‑Fi 时，它在所有屏幕上持续显示一条无法忽略、也不会自动消失的提醒。

[English](README_EN.md) · [开发文档](DEVELOP.md)

## 截图

以下截图由 `make screenshots` 用固定的虚构数据生成：网络名是虚构的 `Studio-WiFi` 与 `Office-Lab`，文案为演示文案，不含任何真实网络、主机或用户信息。

**顶部警示条（banner）**

![顶部警示条，红色调](docs/images/banner-red.png)

![顶部警示条，蓝色调](docs/images/banner-blue.png)

**悬浮警示卡片（card）**

![悬浮警示卡片，琥珀色调](docs/images/card-amber.png)

![悬浮警示卡片，紫色调](docs/images/card-purple.png)

**屏幕描边 + 警示牌（border）**

![屏幕描边与顶部警示牌，绿色调](docs/images/border-green.png)

![屏幕描边与顶部警示牌，石墨色调](docs/images/border-graphite.png)

**设置窗口（settings）**

![设置窗口：文案区，两条演示文案，Studio-WiFi 使用紫色调、Office-Lab 使用蓝色调](docs/images/settings-messages.png)

![设置窗口：受监控的 Wi-Fi 区，包含 Studio-WiFi 与 Office-Lab，并配置了开放网络提醒](docs/images/settings-networks.png)

## 功能

- **三种常驻警告样式**，在设置中即时切换，无需重启：
  1. **顶部警示条**（默认）——每块屏幕可用区域顶部的一条常驻警示条；
  2. **悬浮警示卡片**——每块屏幕右上角的悬浮卡片；
  3. **屏幕描边 + 警示牌**——屏幕四周描边，顶部居中警示牌。
- **文案库**：可维护多条提醒文案，每条都支持 `{WIFI_NAME}` 占位符（显示时替换为当前网络名称），最多 200 字。正在被网络或开放网络规则使用的文案不能删除。
- **每个网络独立配置**：每个受监控的 Wi‑Fi 绑定一条文案和一种色调。色调为七种预设（红、橙、琥珀、蓝、紫、绿、石墨），警告正文始终为高对比白字。
- **开放网络提醒**：连接到开放（无密码）网络时提醒，可单独配置文案与色调，并可选择是否把 WEP 网络也视为不安全。SSID 名单命中时优先使用名单中的配置。
- **精确匹配**：SSID 精确匹配、区分大小写，首尾空格也算差异。
- **菜单栏状态**：命中、未命中、未配置、Wi‑Fi 关闭、无法读取名称各有明确状态；异常状态不会被当作“安全”。
- **登录时自动启动**：基于系统登录项（`SMAppService`），必要时引导你在系统设置中批准。
- 警告**没有关闭按钮**，点击穿透、不抢焦点、始终置顶；离开命中网络、删除配置或关闭 Wi‑Fi 后自动消失。
- 覆盖层**半透明**，不会挡住背后的内容；鼠标移到警告上（描边模式下靠近屏幕边缘也算）时会进一步淡化，移开即恢复。
- **屏幕描边模式**会自动适应全屏应用：普通桌面下描边贴着可用区域（避开菜单栏与 Dock）；当某个应用全屏占满屏幕时，描边改贴物理屏幕四边，不留空隙。
- 多显示器：每块屏幕各有一份覆盖层。

## 系统要求与安装

- **macOS 13 Ventura 或更高版本**（登录项使用 `SMAppService`）。
- 构建只需要命令行工具（Command Line Tools 中的 `clang`），无需完整 Xcode；无第三方依赖。

```bash
make build    # 编译并打包 dist/WiFiSentry.app（ad-hoc 签名）
make run      # 构建并打开应用
make test     # 编译并运行单元测试，期望输出 ALL TESTS PASSED
make install  # 构建并复制到 /Applications，然后打开
make clean    # 删除 build/ 与 dist/
```

默认构建产物是**通用二进制（Intel x86_64 + Apple Silicon arm64）**，面向两种架构的 Mac。需要说明的是：本项目的开发机是 Intel，arm64 切片只做了交叉编译与链接验证，并未在本机实际运行（详见[验证情况](#验证情况)）。

首次启动（无配置文件，或受监控网络为空）会自动打开设置窗口；之后从菜单栏图标选择“设置…”即可打开。

## 使用说明

1. **添加受监控网络**：在“受监控的 Wi‑Fi”区输入网络名称后点“添加”；已连接时也可以点“添加当前网络”。
2. **编辑文案**：在“文案”区新增、选择并编辑文案。`{WIFI_NAME}` 会被替换为当前网络名称；超过 200 字会被拒绝，纯空白文案不会被保存。
3. **选择文案与色调**：每个网络行都有文案下拉框和带色块的色调下拉框；修改即时保存并生效。
4. **开放网络提醒**：在“开放网络提醒”区开关提醒、选择文案与色调，并决定是否把 WEP 视为不安全。
5. **切换警告样式**：在“警告显示”区选择顶部警示条、悬浮警示卡片或屏幕描边。
6. **登录项**：勾选“登录时自动启动”。若系统要求批准，应用会弹窗说明，并可直接打开“系统设置 > 通用 > 登录项”；批准之前它不会自启，复选框显示为混合态（“等待批准”）。

## 登录项说明

在设置窗口或菜单中打开“登录时自动启动”后：

- 若系统直接允许，开关保持开启；
- 若系统要求批准（常见情况），应用会弹窗说明并可直接跳转“系统设置 > 通用 > 登录项”；
- 批准之前应用不会自启，开关显示为“等待批准”（混合态）并给出提示。

建议先 `make install` 安装到 `/Applications`，再启用登录项。

## 配置与数据位置

- 配置文件：`~/Library/Application Support/WiFiSentry/config.json`
- 权限：目录 `0700`、文件 `0600`，仅当前用户可读写；写入为原子写。
- 内容（配置 v2）：`version`、`mode`（`banner` / `card` / `border`）、`messages`（文案库）、`networks`（每个网络的 SSID、文案 id 与色调）、`openNetwork`（开放网络规则）。字段与迁移规则见 [DEVELOP.md](DEVELOP.md#配置-v2-模型)。
- 配置损坏时不会静默覆盖：原文件先备份为 `config.json.corrupt-<时间戳>`，应用回退默认值并弹窗提示。
- 所有修改即时保存，没有“保存/应用”按钮；删除该文件相当于恢复默认设置。

## 隐私与安全

- **不联网**：应用代码不发起任何网络请求，无遥测、无更新检查、无第三方依赖。
- **审计提示（CoreWLAN 套接字）**：读取 Wi‑Fi 接口时，Apple 的 CoreWLAN 框架会在进程内创建一个未绑定的 UDP 套接字（`lsof` 显示为 `UDP *:*`，无本地地址、端口或对端）。应用代码本身不创建套接字、不发起任何出站连接；这是框架行为，其他使用 CoreWLAN 的系统进程中也存在。
- **不申请定位权限**：不链接 CoreLocation，`Info.plist` 不包含定位用途说明；同样不申请屏幕录制、辅助功能、输入监控、麦克风或相机权限。
- **不读取屏幕内容、键盘输入、浏览器数据或钥匙串。**
- **不使用 shell**：仅在需要时通过 `NSTask` 以固定绝对路径执行 `/usr/sbin/networksetup -getairportnetwork <接口名>` 读取当前 Wi‑Fi 名称；接口名必须匹配 `^[a-z]+[0-9]+$`，参数直接传递，不存在命令注入。
- 只读取系统网络状态，不修改网络设置、不自动断网。
- `LSUIElement = true`（无 Dock 图标），不安装后台守护进程或系统扩展。

可复现的核查命令：

```bash
# 1) 运行中的进程没有任何出站连接或监听端口
pgrep -x WiFiSentry
lsof -a -p <pid> -i
# 期望：最多只有一个未绑定的 UDP 套接字（`UDP *:*`，无本地地址、端口或对端），
# 由 CoreWLAN 读取 Wi-Fi 接口时创建；没有 ESTABLISHED / LISTEN 条目。

# 2) 源码中没有联网 API，也没有拼接 shell 命令
grep -rnE 'NSURLSession|NSURLConnection|CFStream|CFSocket|socket\(|curl|wget' src
# 期望：无输出。
grep -rn 'NSTask' src
# 期望：仅 CWWiFiProbe.m 中以固定绝对路径执行 /usr/sbin/networksetup。

# 3) 签名与 Info.plist
codesign -dv dist/WiFiSentry.app
# 期望：Signature=adhoc（ad-hoc 签名、未公证）。
plutil -p dist/WiFiSentry.app/Contents/Info.plist
# 期望：LSUIElement => 1；不含 NSLocationUsageDescription 等权限说明。
```

## 已知限制

- 本应用**只是持续的视觉提醒**：不做 VPN、防火墙、流量审计或 Wi‑Fi 加密强度检测，不会阻止数据泄露，也不会自动断网。
- **退出应用后警告立即消失**（本地普通应用的固有边界）；登录项只能降低忘记启动的概率。
- 应用为 **ad-hoc 签名、未经公证**；在其他 Mac 上首次打开可能被 Gatekeeper 拦截，需要在系统设置中允许或右键打开。
- **登录项依赖系统批准**：注册后通常需要在“系统设置 > 通用 > 登录项”中允许才会真正自启。
- 精确匹配：SSID 的大小写、首尾空格都必须与名单一致。
- 无法读取 Wi‑Fi 名称（`networksetup` 不可用、解析失败等）时，菜单栏与设置窗口会显示异常原因，而不是显示“正常”。
- **视觉与交互验收尚未完成**：覆盖层按“每块已连接屏幕一份”实现，窗口级检查确认每屏各有一份；但全屏应用、切换桌面、Mission Control、点击穿透、多屏排列等视觉效果仍需人工验收。
- 开放网络规则由单元测试覆盖；开发机没有可连接的开放接入点，真实开放网络上的显示仍待人工验证。
- 本机为 Intel：通用二进制的 arm64 切片只验证了编译与链接，未实际运行。

## 验证情况

- `make test` 覆盖：`networksetup` 输出解析、SSID 精确匹配、`{WIFI_NAME}` 渲染、文案校验、色调与模式序列化、安全类型判定、警告选择（名单优先于开放网络规则）、配置读写/迁移/清洗/权限、损坏配置备份、监视器状态变化、登录项状态映射。
- `make build` 产出通用二进制；`lipo -info` 显示 `x86_64 arm64`。arm64 为交叉编译产物，未在本机运行。
- 视觉与交互走查（全屏、Mission Control、多显示器、点击穿透、登录项批准）需由人工完成，本文档不声称已完成。

## 许可证

本项目使用 [MIT 许可证](LICENSE)。

相关文档：[English README](README_EN.md) · [开发文档 DEVELOP.md](DEVELOP.md)
