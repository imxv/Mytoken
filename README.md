# MytokenBar

MytokenBar 是一个 macOS 菜单栏应用，用于快速查看 MyToken 月度积分用量、剩余额度和消耗趋势。

> 本项目依赖公司内网服务，仅适用于能够访问 MyToken 和 CodeFlicker 服务的用户。

## 界面预览

<p align="center">
  <img src="docs/images/app-preview.png" alt="MytokenBar 用量面板，白色与黑色主题" width="600">
</p>

左列为白色主题、右列为黑色主题；三行依次为额度充足、额度告急且刷新失败、登录失效时的面板。

## 功能

- 在菜单栏显示剩余百分比、已用百分比、剩余积分或已用积分
- 展示月度配额、已用积分、剩余积分和本月时间进度
- 分析当前消耗节奏并估算月末用量
- 对比上月同期用量，记录并展示本月累计消耗趋势
- 支持 1、5、15、30 分钟自动刷新和手动刷新
- 黑白单色设计，菜单栏图标随菜单栏自动适配浅色/深色
- 面板为不透明窗口，主题可选跟随系统、白色或黑色
- 支持开机自启和多种菜单栏显示方式
- 支持一键生成用量分享图并保存为 PNG
- 刷新失败时保留上一次成功获取的数据

## 体积与资源占用

以下为 2026-12-07 在本机 Apple Silicon、macOS 27.0.1 环境下，对 arm64 release 构建的实测数据：

| 指标 | 实测值 |
| --- | --- |
| `.app` 包体积 | 约 540 KB |
| 主可执行文件 | 约 455 KB |
| 常驻内存（RSS） | 约 65-78 MiB |

内存数据为多次启动菜单栏进程、待数据读取完成后连续采样 5 次的范围，实际数值会随 macOS、历史数据和当前刷新状态变化。应用没有额外的后台 helper 进程。

## 自动构建

- 向 `main` 推送或提交 Pull Request 时，GitHub Actions 会构建并提供 14 天有效的 ZIP artifact。
- 推送符合 `vX.Y.Z` 格式的 tag 时，GitHub Actions 会自动生成 arm64 安装包并发布到 Releases。
- Release 会将 tag 版本写入应用的 `Info.plist`，避免下载包与显示版本不一致。
- Release 发布成功后会自动更新仓库中的 Homebrew Cask 版本和 SHA256。

## 系统要求

- macOS 13 Ventura 或更高版本
- Apple Silicon Mac（Release 安装包为 arm64 架构）
- 已连接公司网络或 VPN
- 已通过 `codeflicker` 完成登录

## 安装

### Homebrew（推荐）

本仓库自带 Homebrew Cask（位于 `Casks/` 目录），直接把本仓库添加为 tap 即可，不需要额外的仓库。

首次安装先添加 tap，只需执行一次：

```bash
brew tap imxv/mytoken https://github.com/imxv/Mytoken.git
```

Homebrew 7 起默认不加载第三方 tap 中的软件，需要先信任本 Cask（只信任这一个 Cask，同样只需执行一次；更早版本的 Homebrew 没有这个命令，跳过即可）：

```bash
brew trust --cask imxv/mytoken/mytokenbar
```

然后安装：

```bash
brew install --cask mytokenbar
```

每次发布新版本后，Release 流程会自动更新 Cask 的版本号和 SHA256，可通过以下命令升级：

```bash
brew update && brew upgrade --cask mytokenbar
```

卸载（追加 `--zap` 会同时删除用量趋势记录和偏好设置）：

```bash
brew uninstall --cask mytokenbar
```

### curl 一键安装

```bash
curl -fsSL https://raw.githubusercontent.com/imxv/Mytoken/main/install.sh | bash
```

安装脚本会检查 macOS 版本与 CPU 架构，下载最新 Release，并将 `MytokenBar.app` 安装到 `/Applications`。目录不可写时会请求管理员权限。

### 手动安装

1. 前往 [Releases](https://github.com/imxv/Mytoken/releases/latest) 下载最新的 `MytokenBar-*-macos-arm64.zip`。
2. 解压后将 `MytokenBar.app` 移动到“应用程序”目录。

### 首次启动

应用启动后不会显示 Dock 图标，可在系统菜单栏中找到电量条样式的图标。

Release 安装包使用 ad-hoc 签名，未经过 Apple 公证。通过 Homebrew 或浏览器下载安装后，首次打开可能被 macOS 拦截。此时打开“系统设置 › 隐私与安全性”，在页面下方点击“仍要打开”；也可以在终端移除隔离属性后再打开：

```bash
xattr -dr com.apple.quarantine /Applications/MytokenBar.app
```

使用 curl 一键安装时不会附加隔离属性，通常不会出现该提示。

## 登录与使用

MytokenBar 会依次读取以下位置中的登录凭证：

```text
~/.codeflicker/ai-token.json
~/.takumi/ai-token.json
```

如果应用提示未找到登录凭证，请在终端运行 `codeflicker` 并完成登录，然后点击面板右下角的刷新按钮。登录过期时同样需要重新完成 CodeFlicker 登录。

点击菜单栏图标可以查看用量面板。点击面板右下角的“⋯”按钮，或右键点击菜单栏图标，打开设置菜单调整：

- 刷新间隔
- 开机自启
- 菜单栏显示内容
- 数字显示位置
- 面板主题（跟随系统、白色、黑色）
- 打开 MyToken 用量网页

用量加载成功后，面板右下角的保存图标可用。点击后会打开文件选择器，将用量图保存为 PNG；设置菜单中的“保存用量图…”也提供相同功能。

面板打开时可使用快捷键：`⌘R` 刷新、`⌘S` 保存用量图、`⌘,` 打开设置菜单、`Esc` 或 `⌘W` 关闭面板、`⌘Q` 退出应用。

## 从源码构建

需要安装 Xcode Command Line Tools 和 Swift 5.9 或更高版本。

```bash
git clone https://github.com/imxv/Mytoken.git
cd Mytoken
./build.sh
```

构建完成后，应用位于：

```text
dist/MytokenBar.app
```

构建脚本会生成仅支持 Apple Silicon 的 release 版本，并对应用执行 ad-hoc 签名。

## 数据与隐私

- 登录 Token 只从本机凭证文件读取，用于请求公司内部 MyToken 用量接口
- 应用不会把凭证写入项目目录或历史记录文件
- 分享图只包含额度、趋势和数据日期，不包含登录 Token 或用户标识
- 用量趋势保存在本机的 `~/Library/Application Support/MytokenBar/history.json`
- 偏好设置通过 macOS `UserDefaults` 保存在本机

## 常见问题

### 提示“未找到登录凭证”

运行 `codeflicker` 完成登录，再点击面板右下角的刷新按钮。

### 提示“无法连接内网服务”

确认已连接公司网络或 VPN，并检查 MyToken 用量网页是否可以正常访问。

### 无法开启开机自启

前往“系统设置 > 通用 > 登录项与扩展”，手动将 MytokenBar 添加到登录项。

### 菜单栏没有显示图标

MytokenBar 是菜单栏应用，不会显示 Dock 图标。菜单栏空间不足时，图标可能被系统或菜单栏管理工具隐藏。
