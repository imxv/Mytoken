#!/bin/bash
set -euo pipefail

readonly REPOSITORY="imxv/Mytoken"
readonly APP_NAME="MytokenBar"
readonly INSTALL_DIR="/Applications"

fail() {
    echo "错误: $*" >&2
    exit 1
}

[[ "$(uname -s)" == "Darwin" ]] || fail "MytokenBar 仅支持 macOS"
[[ "$(uname -m)" == "arm64" ]] || fail "当前安装包仅支持 Apple Silicon Mac"

macos_major=$(sw_vers -productVersion | cut -d. -f1)
(( macos_major >= 13 )) || fail "需要 macOS 13 Ventura 或更高版本"

echo "==> 获取最新版本"
work_dir=$(mktemp -d "${TMPDIR:-/tmp}/mytokenbar-install.XXXXXX")
trap 'rm -rf "$work_dir"' EXIT

github_token=${GITHUB_TOKEN:-${GH_TOKEN:-}}
if [[ -n "$github_token" ]]; then
    command -v gh >/dev/null 2>&1 || fail "访问私有仓库需要安装 GitHub CLI (gh)"
    release_tag=$(GH_TOKEN="$github_token" gh api "repos/$REPOSITORY/releases/latest" --jq .tag_name)
    archive_name="$APP_NAME-$release_tag-macos-arm64.zip"
    echo "==> 下载 $APP_NAME $release_tag"
    GH_TOKEN="$github_token" gh release download "$release_tag" \
        --repo "$REPOSITORY" \
        --pattern "$archive_name" \
        --dir "$work_dir"
else
    release_url=$(curl -fsSL -o /dev/null -w '%{url_effective}' \
        "https://github.com/$REPOSITORY/releases/latest")
    release_tag=${release_url##*/}
    [[ "$release_tag" == v* ]] || fail "无法确定最新版本"
    archive_name="$APP_NAME-$release_tag-macos-arm64.zip"
    download_url="https://github.com/$REPOSITORY/releases/download/$release_tag/$archive_name"
    echo "==> 下载 $APP_NAME $release_tag"
    curl -fL --retry 3 --progress-bar "$download_url" -o "$work_dir/$archive_name"
fi

/usr/bin/ditto -x -k "$work_dir/$archive_name" "$work_dir/unpacked"

source_app="$work_dir/unpacked/$APP_NAME.app"
[[ -x "$source_app/Contents/MacOS/$APP_NAME" ]] || fail "下载的安装包无效"

target_app="$INSTALL_DIR/$APP_NAME.app"
needs_sudo=false
if [[ ! -w "$INSTALL_DIR" ]]; then
    needs_sudo=true
fi

run_install_command() {
    if [[ "$needs_sudo" == true ]]; then
        sudo "$@"
    else
        "$@"
    fi
}

echo "==> 安装到 $target_app"
if [[ -e "$target_app" ]]; then
    run_install_command rm -rf -- "$target_app"
fi
run_install_command /usr/bin/ditto "$source_app" "$target_app"

echo "==> 安装完成，可从应用程序目录启动 $APP_NAME"
