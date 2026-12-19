#!/usr/bin/env bash
# Build ZanCAD for macOS, Windows and Linux into build/<target>/.
#
#   tools/build_all.sh [mac|mac-x64|win|win-arm64|linux|linux-arm64 ...]  (default: mac win linux)
#
# ZANC selects the compiler (defaults to `zanc` on PATH or ../zan-lang/build/zanc[.exe]).
set -euo pipefail
cd "$(dirname "$0")/.."

HOST_OS=$(uname -s 2>/dev/null || echo unknown)
HOST_ARCH=$(uname -m 2>/dev/null || echo unknown)
IS_WIN_HOST=0
case "$HOST_OS" in
    MINGW*|MSYS*|CYGWIN*) IS_WIN_HOST=1 ;;
esac

ZANC=${ZANC:-$(command -v zanc || true)}
if [ -z "$ZANC" ] || [ ! -x "$ZANC" ]; then
    if [ "$IS_WIN_HOST" = "1" ] && [ -x "../zan-lang/build/zanc.exe" ]; then
        ZANC="../zan-lang/build/zanc.exe"
    else
        ZANC="../zan-lang/build/zanc"
    fi
fi

# -Os：zanc 的优化器在 -O1/-O2/-O3 下出现过按代码布局触发的错误编译（joyspinch/zan-lang#93）；
# -Os 通过全部已知复现且性能接近 -O2。构建前先以同一优化级别运行核心测试，失败则不出包。
OPT=${OPT:--Os}
mkdir -p build
GATE_BIN="build/core_tests_gate"
[ "$IS_WIN_HOST" = "1" ] && GATE_BIN="build/core_tests_gate.exe"
echo "== core tests ($OPT)"
"$ZANC" src/core tests/CoreTests.zan --auto-stdlib $OPT -o "$GATE_BIN"
if ! "./$GATE_BIN"; then
    echo "core tests failed at $OPT: refusing to build (possible miscompilation)" >&2
    exit 1
fi
# 界面设计稿、SVG 图标集与系统皮肤烘进可执行文件：按 zanc src 构建时 zan.proj 的 gen.embed 不生效
EMBED=(--embed src/ZanCAD.html=ZanCAD.html)
if [ -f assets/icons/cad.json ]; then
    EMBED+=(--embed assets/icons/cad.json=icons/cad.json)
fi
ZAN_GUI_SKINS=${ZAN_GUI_SKINS:-../zan-lang/packages/Zan.Gui/skins}
if [ ! -d "$ZAN_GUI_SKINS" ] && [ -d "$HOME/.zan/packages/Zan.Gui/skins" ]; then
    ZAN_GUI_SKINS="$HOME/.zan/packages/Zan.Gui/skins"
fi
if [ -d "$ZAN_GUI_SKINS" ]; then
    EMBED+=(--embed "$ZAN_GUI_SKINS"=skins)
fi
UPDHELPER=(src/core/Update.zan tools/update/Updater.zan)
PUBLISH=(src/core/Update.zan src/core/UpdateKeys.zan tools/update/Publish.zan)
targets=("$@")
[ ${#targets[@]} -eq 0 ] && targets=(mac win linux)

mkdir -p build/tools
PUB_BIN="build/tools/zancad-publish"
[ "$IS_WIN_HOST" = "1" ] && PUB_BIN="build/tools/zancad-publish.exe"
"$ZANC" "${PUBLISH[@]}" --auto-stdlib $OPT -o "$PUB_BIN"

build_target() {
    local label="$1"
    local triple="$2"
    local outdir="$3"
    local ext="$4"
    shift 4
    local gui_extra=("$@")
    local tf=()
    local is_native=0
    if [ "$triple" = "win-x64" ] && [ "$IS_WIN_HOST" = "1" ] && [ "$HOST_ARCH" = "x86_64" ]; then is_native=1; fi
    if [ "$triple" = "macos-arm64" ] && [ "$HOST_OS" = "Darwin" ] && [ "$HOST_ARCH" = "arm64" ]; then is_native=1; fi
    if [ "$triple" = "macos-x64" ] && [ "$HOST_OS" = "Darwin" ] && [ "$HOST_ARCH" = "x86_64" ]; then is_native=1; fi
    if [ "$triple" = "linux-x64" ] && [ "$HOST_OS" = "Linux" ] && [ "$HOST_ARCH" = "x86_64" ]; then is_native=1; fi
    if [ "$triple" = "linux-arm64" ] && [ "$HOST_OS" = "Linux" ] && [ "$HOST_ARCH" = "aarch64" ]; then is_native=1; fi
    [ "$is_native" = "0" ] && tf=(--target "$triple")

    echo "== build $label ($triple -> $outdir)"
    mkdir -p "$outdir"
    mkdir -p "$outdir/examples"
    cp -R assets/examples/threeview "$outdir/examples/"
    "$ZANC" src --auto-stdlib $OPT "${tf[@]}" "${EMBED[@]}" "${gui_extra[@]}" -o "$outdir/ZanCAD$ext"
    "$ZANC" cli/BatchCli.zan src/core --auto-stdlib $OPT "${tf[@]}" -o "$outdir/zancad-cli$ext"
    "$ZANC" "${UPDHELPER[@]}" --auto-stdlib $OPT "${tf[@]}" -o "$outdir/zancad-update$ext"
}

for t in "${targets[@]}"; do
    case "$t" in
        mac|mac-arm64) build_target "$t" macos-arm64 build/macos "" ;;
        mac-x64)       build_target "$t" macos-x64   build/macos-x64 "" ;;
        win|win-x64)   build_target "$t" win-x64     build/win-x64 ".exe" --subsystem windows --icon assets/icon.ico ;;
        win-arm64)     build_target "$t" win-arm64   build/win-arm64 ".exe" --subsystem windows --icon assets/icon.ico ;;
        linux|linux-x64) build_target "$t" linux-x64 build/linux-x64 "" ;;
        linux-arm64)   build_target "$t" linux-arm64 build/linux-arm64 "" ;;
        *) echo "unknown target: $t (mac|mac-x64|win|win-arm64|linux|linux-arm64)" >&2; exit 2 ;;
    esac
done
