#!/bin/bash
# One-shot macOS app installer for Xiaomi Pad 6S Pro (UniXNU macOS 27.3)
# Installs third-party apps from official DMGs; no Apple ID / App Store needed.
set -u

TMP="/tmp/macos-apps-$$"
UA="Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.0 Safari/605.1.15"
mkdir -p "$TMP"
cleanup() {
  if [ -d "$TMP/mnt" ]; then hdiutil detach "$TMP/mnt" >/dev/null 2>&1; fi
  rm -rf "$TMP"
}
trap cleanup EXIT

echo "== 检查 /Applications 并安装 =="

install_dmg() {
  name="$1"; url="$2"; app="$3"
  dest="/Applications/$app"
  if [ -d "$dest" ]; then
    echo "[跳过] $name 已安装: $dest"
    return 0
  fi
  echo ""
  echo "==> [$name] 下载中..."
  dmg="$TMP/$name.dmg"
  mnt="$TMP/mnt"
  if ! curl -A "$UA" -fL --retry 3 --connect-timeout 20 -o "$dmg" "$url"; then
    echo "[失败] $name 下载失败"
    return 1
  fi
  echo "==> [$name] 挂载并复制到 /Applications..."
  rm -rf "$mnt"; mkdir -p "$mnt"
  if ! hdiutil attach -nobrowse -readonly -mountpoint "$mnt" "$dmg" >/dev/null 2>&1; then
    echo "[失败] $name 无法挂载 dmg"
    return 1
  fi
  src="$mnt/$app"
  if [ ! -d "$src" ]; then
    src="$(find "$mnt" -maxdepth 2 -name '*.app' -print -quit 2>/dev/null)"
  fi
  if [ -z "$src" ] || [ ! -d "$src" ]; then
    echo "[失败] $name 的 dmg 里没找到 .app"
    hdiutil detach "$mnt" >/dev/null 2>&1
    return 1
  fi
  if ! cp -R "$src" /Applications/ 2>/dev/null; then
    echo "==> [$name] 需要管理员权限，请在弹出的系统窗口输入 Mac 密码..."
    osascript -e "do shell script \"cp -R '$(printf '%s' "$src" | sed "s/'/\\\\'/g")' /Applications/\" with administrator privileges" || {
      echo "[失败] $name 复制失败"
      hdiutil detach "$mnt" >/dev/null 2>&1
      return 1
    }
  fi
  xattr -dr com.apple.quarantine "$dest" >/dev/null 2>&1 || true
  hdiutil detach "$mnt" >/dev/null 2>&1
  rm -f "$dmg"
  echo "[完成] $name -> $dest"
}

install_dmg "QQ" "https://qqdl.gtimg.cn/qqfile/QQNTV2/9.9.38/release/0c113845/QQ_7.0.6_261216_01.dmg" "QQ.app"
install_dmg "微信" "https://dldir1.qq.com/weixin/Universal/Mac/xWeChatMac_universal_4.2.2.13_270861.dmg" "WeChat.app"
install_dmg "网易云音乐" "https://d1.music.126.net/dmusic/NeteaseCloudMusic_Music_official_3.1.15.3480_arm64.dmg" "NeteaseMusic.app"
install_dmg "QQ音乐" "https://c.y.qq.com/cgi-bin/file_redirect.fcg?bid=dldir&file=ecosfile%2Fmusic_clntupate%2Fmac%2Fother%2FQQMusicMac11.12.0Build01.dmg&sign=1-0c58d5cc333cbb8768a0b6329cf28434a3ea19671274a416d1f3e64a8f27d73f-6b24d923" "QQMusic.app"
install_dmg "IINA" "https://dl.iina.io/IINA.v1.5.2.dmg" "IINA.app"
install_dmg "哔哩哔哩" "https://dl.hdslb.com/mobile/fixed/pc_electron_mac/bili_mac.dmg" "哔哩哔哩.app"
install_dmg "WPS Office" "https://wdl1.pcfg.cache.wpscdn.com/wpsdl/macwpsoffice/download/installer/i18n/WPSOffice_arm64_0024.31300027.dmg" "wpsoffice.app"

# 输入法：搜狗输入法（用户级安装，不需要管理员密码）
if [ -d "$HOME/Library/Input Methods/SogouInput.app" ]; then
  echo "[跳过] 搜狗输入法 已存在"
else
  echo ""
  echo "==> [搜狗输入法] 下载并解压到 ~/Library/Input Methods ..."
  sogou_zip="$TMP/sogou_mac_625e.zip"
  curl -A "$UA" -fL --retry 3 --connect-timeout 20 -o "$sogou_zip" "https://ime.gtimg.com/pc/sogou_mac_625e.zip" || echo "[失败] 搜狗输入法下载失败"
  if [ -s "$sogou_zip" ]; then
    mkdir -p "$TMP/sogou_ext" "$HOME/Library/Input Methods"
    unzip -q -o "$sogou_zip" -d "$TMP/sogou_ext" 2>/dev/null
    inner="$TMP/sogou_ext/sogou_mac_625e.app/Contents/Resources/SogouInput.zip"
    if [ -f "$inner" ]; then
      unzip -q -o "$inner" -d "$TMP/sogou_inner" 2>/dev/null
      if [ -d "$TMP/sogou_inner/SogouInput.app" ]; then
        rm -rf "$HOME/Library/Input Methods/SogouInput.app"
        cp -R "$TMP/sogou_inner/SogouInput.app" "$HOME/Library/Input Methods/" && \
          xattr -dr com.apple.quarantine "$HOME/Library/Input Methods/SogouInput.app" >/dev/null 2>&1 || true
        echo "[完成] 搜狗输入法 -> ~/Library/Input Methods/SogouInput.app"
      else
        echo "[失败] 搜狗输入法解压后没找到 SogouInput.app"
      fi
    else
      echo "[失败] 搜狗输入法压缩包里没有内层 SogouInput.zip"
    fi
  fi
fi

echo ""
echo "== 全部处理完毕 =="
echo "提示：搜狗输入法若没出现在输入法列表，打开 系统设置 -> 键盘 -> 输入法 -> 编辑，添加“搜狗输入法”，可能需要注销/重启一次。"
echo "已安装的应用在 /Applications 里；首次打开若提示未验证开发者，右键 -> 打开 即可（脚本已尽量清除隔离属性）。"
