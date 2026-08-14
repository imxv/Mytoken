# MytokenBar

MytokenBar 是一个 macOS 菜单栏应用，用于快速查看 MyToken 月度积分用量、剩余额度和消耗趋势。

> 本项目依赖公司内网服务，仅适用于能够访问 MyToken 和 CodeFlicker 服务的用户。

## 界面预览

<p align="center">
  <img src="docs/images/app-preview.png" alt="MytokenBar 实际运行效果" width="420">
</p>

## 功能

- 在菜单栏显示剩余百分比、已用百分比、剩余积分或已用积分
- 展示月度配额、已用积分、剩余积分和本月时间进度
- 分析当前消耗节奏并估算月末用量
- 对比上月同期用量，记录并展示本月累计消耗趋势
- 支持 1、5、15、30 分钟自动刷新和手动刷新
- 支持开机自启、浅色/深色外观和多种菜单栏显示方式
- 支持一键生成用量分享图并保存为 PNG
- 刷新失败时保留上一次成功获取的数据

## 体积与资源占用

以下为 2026-08-10 在本机 Apple Silicon、macOS 26.6 环境下，对 arm64 release 构建的实测数据：

| 指标 | 实测值 |
| --- | --- |
| `.app` 包体积 | 约 484 KB |
| 主可执行文件 | 约 399 KB |
| 常驻内存（RSS） | 约 60.8-61.8 MiB |

内存数据通过启动后的菜单栏进程连续采样 5 次获得，实际数值会随 macOS、历史数据和当前刷新状态变化。应用没有额外的后台 helper 进程。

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

仓库目前为私有仓库，请先安装 [GitHub CLI](https://cli.github.com/) 并完成授权：

```bash
gh auth login && gh auth setup-git
```

随后一键安装：

```bash
brew tap imxv/mytoken https://github.com/imxv/Mytoken.git && HOMEBREW_GITHUB_API_TOKEN="$(gh auth token)" brew install --cask mytokenbar
```

后续可通过以下命令升级：

```bash
brew update && HOMEBREW_GITHUB_API_TOKEN="$(gh auth token)" brew upgrade --cask mytokenbar
```

### curl 一键安装

```bash
GITHUB_TOKEN="$(gh auth token)" bash -c 'curl -fsSL -H "Authorization: Bearer $GITHUB_TOKEN" https://raw.githubusercontent.com/imxv/Mytoken/main/install.sh | bash'
```

安装脚本会使用 GitHub CLI 的授权访问私有 Release，检查 macOS 版本与 CPU 架构，并将最新的 `MytokenBar.app` 安装到 `/Applications`。目录不可写时会请求管理员权限。

### 手动安装

1. 前往 [Releases](https://github.com/imxv/Mytoken/releases/latest) 下载最新的 `MytokenBar-*-macos-arm64.zip`。
2. 解压后将 `MytokenBar.app` 移动到“应用程序”目录。

首次启动时，右键点击应用并选择“打开”，然后确认运行。应用启动后不会显示 Dock 图标，可在系统菜单栏中找到电量条样式的图标。

Release 安装包使用 ad-hoc 签名，未经过 Apple 公证，因此首次启动可能出现 macOS 安全提示。

## 登录与使用

MytokenBar 会依次读取以下位置中的登录凭证：

```text
~/.codeflicker/ai-token.json
~/.takumi/ai-token.json
```

如果应用提示未找到登录凭证，请在终端运行 `codeflicker` 并完成登录，然后返回菜单栏选择“立即刷新”。登录过期时同样需要重新完成 CodeFlicker 登录。

点击菜单栏图标可以查看用量面板，并使用菜单调整：

- 刷新间隔
- 开机自启
- 菜单栏显示内容
- 数字显示位置
- 打开 MyToken 用量网页

用量加载成功后，面板右下角会出现保存图标。点击后会打开文件选择器，将用量图保存为 PNG；菜单中的“保存用量图…”也提供相同功能。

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

运行 `codeflicker` 完成登录，再从菜单中选择“立即刷新”。

### 提示“无法连接内网服务”

确认已连接公司网络或 VPN，并检查 MyToken 用量网页是否可以正常访问。

### 无法开启开机自启

前往“系统设置 > 通用 > 登录项与扩展”，手动将 MytokenBar 添加到登录项。

### 菜单栏没有显示图标

MytokenBar 是菜单栏应用，不会显示 Dock 图标。菜单栏空间不足时，图标可能被系统或菜单栏管理工具隐藏。
