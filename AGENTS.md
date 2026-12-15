# AGENTS.md

本文件记录仓库约定，供人和 AI agent 参考。

## 项目是什么

WiFiSentry 是一个 macOS 菜单栏 Wi‑Fi 提醒应用：当连接受监控或开放/不安全的 Wi‑Fi 网络时，在所有屏幕的常驻置顶覆盖层上显示提醒（横幅、卡片或屏幕描边三种样式）。覆盖层不接收鼠标事件（可点击穿透），不播放声音，也不使用转瞬即逝的系统弹窗。使用 Objective‑C + AppKit 编写，无第三方依赖。

## 常用命令

- `make build`：编译应用并生成 `dist/WiFiSentry.app`。
- `make run`：构建并启动应用。
- `make test`：编译并运行 `tests/` 下的单元测试。
- `make screenshots`：用假数据生成界面截图到 `docs/images/`。
- `make install`：构建并安装到 `/Applications`。

## 硬性约束

- 不得加入网络请求（应用不联网）。
- 不得申请定位权限。
- 不得调用 shell，也不得执行任意外部命令。
- 不得引入第三方依赖，只用系统框架。
- SSID 只能经固定路径 `/usr/sbin/networksetup` 读取；不要改用其他途径。

## 代码约定

- 纯逻辑放在 `CWDecision` / `CWConfigStore`，并为它们编写测试。
- UI 放在对应的 controller / view 文件里。
- 界面文案使用中文。

## 文档索引

- `README.md`：项目说明与使用文档。
- `README_EN.md`：英文说明。
- `DEVELOP.md`：开发与构建指南。
- `docs/superpowers/`：设计文档与实施计划。
