#!/usr/bin/env bash
#
# install.sh — DeepSeek Harness (dsh) CLI 一键安装脚本（Linux）
#
# 用法:
#   bash install.sh                            # 默认安装 0.2.2-rc.5
#   bash install.sh --version 0.2.2-rc.5
#   bash install.sh --prefix "$HOME/.local"    # 装到用户目录，不需要 root
#   bash install.sh --no-bwrap                 # 跳过 bubblewrap（沙箱 runner）
#   bash install.sh --yes                      # 无人值守
#
# 环境变量:
#   DSH_VERSION     同 --version
#   INSTALL_PREFIX  同 --prefix
#
set -euo pipefail

[ -n "${BASH_VERSION:-}" ] || { echo "请用 bash 运行: bash install.sh" >&2; exit 1; }

DSH_PACKAGE="@deepseek-ai/dsh"
DSH_VERSION="${DSH_VERSION:-0.2.2-rc.5}"
NODE_MIN_MAJOR=24
NODE_MIN_MINOR=9
NPM_PREFIX="${INSTALL_PREFIX:-}"
WITH_BWRAP=1
ASSUME_YES=0
NPM_MIRROR="https://registry.npmmirror.com"
NODE_MIRROR="https://npmmirror.com/mirrors/node/"

if [ -t 1 ]; then
  C_RESET=$'\033[0m'; C_INFO=$'\033[36m'; C_OK=$'\033[32m'; C_WARN=$'\033[33m'; C_ERR=$'\033[31m'
else
  C_RESET=''; C_INFO=''; C_OK=''; C_WARN=''; C_ERR=''
fi

info() { printf '%s==>%s %s\n' "$C_INFO" "$C_RESET" "$*"; }
ok()   { printf '%s  ok%s %s\n' "$C_OK" "$C_RESET" "$*"; }
warn() { printf '%s warn %s %s\n' "$C_WARN" "$C_RESET" "$*" >&2; }
die()  { printf '%s  err %s %s\n' "$C_ERR" "$C_RESET" "$*" >&2; exit 1; }

usage() {
  cat <<'EOF'
install.sh — DeepSeek Harness (dsh) CLI 一键安装脚本（Linux）

选项:
  --version <ver>   安装指定的 dsh 版本（默认 0.2.2-rc.5）
  --prefix <dir>    npm 全局安装目录（默认自动选可写目录）
  --no-bwrap        跳过 bubblewrap 安装
  --yes, -y         无人值守，不询问
  -h, --help        显示本帮助
EOF
}

while [ $# -gt 0 ]; do
  case "$1" in
    --version)  [ $# -ge 2 ] || die "--version 需要一个值"; DSH_VERSION="$2"; shift 2 ;;
    --prefix)   [ $# -ge 2 ] || die "--prefix 需要一个值";  NPM_PREFIX="$2"; shift 2 ;;
    --no-bwrap) WITH_BWRAP=0; shift ;;
    --yes|-y)   ASSUME_YES=1; shift ;;
    -h|--help)  usage; exit 0 ;;
    *) die "未知参数: $1（用 --help 查看用法）" ;;
  esac
done

# ---------------------------------------------------------------- 基础检查
[ "$(uname -s)" = "Linux" ] || die "本脚本只支持 Linux；macOS/Windows 请用桌面端或手动 npm 安装"

if [ "$(id -u)" -eq 0 ]; then SUDO=""; else SUDO="sudo"; fi
have() { command -v "$1" >/dev/null 2>&1; }

if   have apt-get; then PKG_MGR="apt"
elif have dnf;     then PKG_MGR="dnf"
elif have yum;     then PKG_MGR="yum"
elif have pacman;  then PKG_MGR="pacman"
else PKG_MGR=""
fi

# ---------------------------------------------------------------- Node.js
node_version_ok() {
  have node || return 1
  local v major minor
  v="$(node -p 'process.versions.node' 2>/dev/null)" || return 1
  major="${v%%.*}"
  minor="${v#*.}"; minor="${minor%%.*}"
  if [ "$major" -gt "$NODE_MIN_MAJOR" ]; then return 0; fi
  if [ "$major" -eq "$NODE_MIN_MAJOR" ] && [ "$minor" -ge "$NODE_MIN_MINOR" ]; then return 0; fi
  return 1
}

install_node() {
  info "安装 Node.js ${NODE_MIN_MAJOR}.x（通过 nvm，不动系统 node）"
  export NVM_DIR="${NVM_DIR:-$HOME/.nvm}"
  if [ ! -s "$NVM_DIR/nvm.sh" ]; then
    have git || die "缺少 git，无法安装 nvm。请先安装 git 与 curl 后重试"
    git clone --depth 1 https://github.com/nvm-sh/nvm.git "$NVM_DIR" >/dev/null 2>&1 \
      || die "克隆 nvm 失败；请检查网络，或手动安装 Node ${NODE_MIN_MAJOR}.${NODE_MIN_MINOR}+"
  fi
  # shellcheck disable=SC1091
  . "$NVM_DIR/nvm.sh"

  if ! nvm install "$NODE_MIN_MAJOR" >/dev/null 2>&1; then
    warn "官方 node 源不可用，改用 npmmirror 重试"
    export NVM_NODEJS_ORG_MIRROR="$NODE_MIRROR"
    nvm install "$NODE_MIN_MAJOR" >/dev/null 2>&1 \
      || die "nvm install ${NODE_MIN_MAJOR} 失败，请检查网络后重试"
  fi
  nvm alias default "$NODE_MIN_MAJOR" >/dev/null 2>&1 || true
  ok "Node $(node -v) 就绪"
}

if node_version_ok; then
  ok "Node $(node -v) 满足要求（>= ${NODE_MIN_MAJOR}.${NODE_MIN_MINOR}）"
else
  if have node; then warn "当前 Node 版本低于 ${NODE_MIN_MAJOR}.${NODE_MIN_MINOR}，将安装新版"; fi
  install_node
  node_version_ok || die "Node 版本仍不满足要求，请手动安装 Node ${NODE_MIN_MAJOR}.${NODE_MIN_MINOR}+"
fi

have npm || die "找不到 npm，请检查 Node 安装"

# ---------------------------------------------------------------- npm 前缀
GLOBAL_PREFIX="$(npm config get prefix 2>/dev/null || true)"
case "$GLOBAL_PREFIX" in
  ""|null|undefined) GLOBAL_PREFIX="/usr/local" ;;
esac

if [ -z "$NPM_PREFIX" ]; then
  if [ "$(id -u)" -eq 0 ] || [ -w "$GLOBAL_PREFIX" ]; then
    NPM_PREFIX=""
  else
    NPM_PREFIX="$HOME/.local"
    warn "全局目录 ${GLOBAL_PREFIX} 不可写，改用用户目录 ${NPM_PREFIX}（不污染系统）"
  fi
fi

# ---------------------------------------------------------------- 安装 dsh
SPEC="${DSH_PACKAGE}@${DSH_VERSION}"
npm_install() {
  if [ -n "$NPM_PREFIX" ]; then
    npm install -g --prefix "$NPM_PREFIX" --no-fund --no-audit "$@" "$SPEC"
  else
    npm install -g --no-fund --no-audit "$@" "$SPEC"
  fi
}

info "安装 ${SPEC}"
if ! npm_install; then
  warn "默认 registry 失败，改用 ${NPM_MIRROR} 重试"
  npm_install --registry="$NPM_MIRROR" || die "安装失败，请检查网络或 npm 配置"
fi

DSH_BIN=""
if [ -n "$NPM_PREFIX" ] && [ -x "$NPM_PREFIX/bin/dsh" ]; then
  DSH_BIN="$NPM_PREFIX/bin/dsh"
else
  DSH_BIN="$(command -v dsh || true)"
  if [ -z "$DSH_BIN" ] && [ -x "$GLOBAL_PREFIX/bin/dsh" ]; then
    DSH_BIN="$GLOBAL_PREFIX/bin/dsh"
  fi
fi
[ -n "$DSH_BIN" ] || die "安装完成但找不到 dsh 可执行文件"
ok "已安装 $( "$DSH_BIN" --version 2>/dev/null || echo 'dsh' )  路径: $DSH_BIN"

case ":${PATH}:" in
  *":$(dirname "$DSH_BIN"):"*) ;;
  *) warn "$(dirname "$DSH_BIN") 不在 PATH 中。加到 ~/.bashrc：
       export PATH=\"$(dirname "$DSH_BIN"):\$PATH\"" ;;
esac

# ---------------------------------------------------------------- bubblewrap
install_bwrap() {
  case "$PKG_MGR" in
    apt)     $SUDO apt-get update -qq && $SUDO apt-get install -y bubblewrap ;;
    dnf|yum) $SUDO "$PKG_MGR" install -y bubblewrap ;;
    pacman)  $SUDO pacman -S --noconfirm bubblewrap ;;
    *)       return 1 ;;
  esac
}

if [ "$WITH_BWRAP" -eq 1 ]; then
  if have bwrap; then
    ok "bubblewrap 已安装"
  elif [ -z "$PKG_MGR" ]; then
    warn "未识别的包管理器，请手动安装 bubblewrap"
    WITH_BWRAP=0
  elif [ "$(id -u)" -ne 0 ] && [ ! -t 0 ]; then
    warn "非交互模式无法提权，请手动执行: sudo apt install -y bubblewrap"
    WITH_BWRAP=0
  elif [ -t 0 ] && [ "$ASSUME_YES" -ne 1 ]; then
    printf '安装 bubblewrap（沙箱 runner，建议装）？[Y/n] '
    read -r ans </dev/tty || ans="y"
    case "$ans" in [Nn]*) WITH_BWRAP=0 ;; esac
  fi

  if [ "$WITH_BWRAP" -eq 1 ] && ! have bwrap; then
    info "安装 bubblewrap"
    if install_bwrap; then
      ok "bubblewrap 就绪"
    else
      warn "bubblewrap 安装失败；dsh 仍可运行，但沙箱可能以 SANDBOX_UNAVAILABLE 拒绝命令"
    fi
  fi
fi

# ---------------------------------------------------------------- 完成
printf '\n%s安装完成%s\n\n' "$C_OK" "$C_RESET"
cat <<'EOF'
下一步:
  cd ~/work                 # 启动目录会成为默认工作区
  dsh web --port 8787       # 服务器没有浏览器时加 --no-open

浏览器打开 http://127.0.0.1:8787
进入 设置 → 模型，填入 DeepSeek API Key 即可使用。
EOF
