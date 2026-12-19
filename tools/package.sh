#!/usr/bin/env bash
# Package ZanCAD builds from build/<target>/ into dist/.
#
#   tools/package.sh [mac|win|linux ...]      (default: all three)
#
# Run tools/build_all.sh first. Outputs:
#   dist/ZanCAD-<ver>-macos-arm64.dmg   ZanCAD.app (ad-hoc signed) + docs
#   dist/ZanCAD-<ver>-win-x64.zip       ZanCAD.exe + DLLs + language packs + docs
#   dist/ZanCAD-<ver>-linux-x64.tar.gz  binary + language packs + icon + install.sh + docs
#
# The macOS app is signed ad hoc only. Distributing it to other Macs without
# Gatekeeper warnings needs a Developer ID certificate and notarization:
#   SIGN_ID="Developer ID Application: …" tools/package.sh mac
#   xcrun notarytool submit dist/ZanCAD-…dmg --keychain-profile … --wait
set -euo pipefail
cd "$(dirname "$0")/.."

VERSION=$(sed -n 's/.*const string Version = "\(.*\)";.*/\1/p' src/AppInfo.zan)
[ -n "$VERSION" ] || { echo "cannot read AppInfo.Version" >&2; exit 1; }
NUMVER=${VERSION%%-*}          # 1.0.0-beta.1 -> 1.0.0 (CFBundle versions must be numeric)
SDK=${ZAN_SDK:-../zan-lang}
SIGN_ID=${SIGN_ID:--}
DIST=dist
mkdir -p "$DIST"

[ -f assets/icon.png ] || python3 tools/make_icon.py

# 保留解开的安装根，供 tools/update 的 zancad-publish 打更新包：dist/app/<平台>/
keep_root() {
    rm -rf "$DIST/app/$1"
    mkdir -p "$DIST/app/$1"
    cp -R "$2" "$DIST/app/$1/"
}

docs() {   # copy user-facing docs into $1
    mkdir -p "$1"
    cp README.md LICENSE docs/ThreeView.md "$1/"
    cp docs/manual.*.md "$1/" 2>/dev/null || true
}

package_mac() {
    local bin=build/macos/ZanCAD
    [ -x "$bin" ] || { echo "missing $bin (run tools/build_all.sh mac)" >&2; exit 1; }
    local stage="$DIST/stage-mac"
    local app="$stage/ZanCAD.app"
    rm -rf "$stage"
    mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources/assets"
    cp "$bin" "$app/Contents/MacOS/ZanCAD"
    [ -x build/macos/zancad-cli ] && cp build/macos/zancad-cli "$app/Contents/MacOS/zancad-cli"
    cp build/macos/zancad-update "$app/Contents/MacOS/zancad-update"
    # GUI/image drivers are loaded through @rpath; ship them beside the executable
    # (@loader_path is already an rpath) and drop the absolute SDK rpaths so the
    # bundle never reaches outside itself.
    cp "$SDK/packages/Zan.Gui/src/Gui/drivers/macos-arm64/libzan_gui.dylib" "$app/Contents/MacOS/"
    cp "$SDK/packages/Zan.Drawing/src/System/Drawing/Imaging/drivers/macos-arm64/libzan_image.dylib" "$app/Contents/MacOS/"
    otool -l "$app/Contents/MacOS/ZanCAD" | awk '/LC_RPATH/{getline; getline; print $2}' | while read -r rp; do
        [ "$rp" = "@loader_path" ] && continue
        install_name_tool -delete_rpath "$rp" "$app/Contents/MacOS/ZanCAD" 2>/dev/null || true
    done
    cp -R assets/lang "$app/Contents/Resources/assets/"
    cp -R assets/examples "$app/Contents/MacOS/"

    local iconset="$stage/ZanCAD.iconset"
    mkdir -p "$iconset"
    for s in 16 32 128 256 512; do
        sips -z $s $s assets/icon.png --out "$iconset/icon_${s}x${s}.png" >/dev/null
        sips -z $((s*2)) $((s*2)) assets/icon.png --out "$iconset/icon_${s}x${s}@2x.png" >/dev/null
    done
    iconutil -c icns "$iconset" -o "$app/Contents/Resources/ZanCAD.icns"
    rm -rf "$iconset"

    cat > "$app/Contents/Info.plist" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleName</key><string>ZanCAD</string>
  <key>CFBundleDisplayName</key><string>ZanCAD</string>
  <key>CFBundleIdentifier</key><string>app.zancad.ZanCAD</string>
  <key>CFBundleExecutable</key><string>ZanCAD</string>
  <key>CFBundleIconFile</key><string>ZanCAD</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleShortVersionString</key><string>$NUMVER</string>
  <key>CFBundleVersion</key><string>$NUMVER</string>
  <key>ZanCADVersion</key><string>$VERSION</string>
  <key>LSMinimumSystemVersion</key><string>12.0</string>
  <key>NSHighResolutionCapable</key><true/>
  <key>LSApplicationCategoryType</key><string>public.app-category.graphics-design</string>
</dict>
</plist>
EOF
    codesign --force --deep --sign "$SIGN_ID" "$app"
    codesign --verify --deep --strict "$app"

    keep_root macos-arm64 "$app"
    docs "$stage"
    ln -s /Applications "$stage/Applications"
    local dmg="$DIST/ZanCAD-$VERSION-macos-arm64.dmg"
    rm -f "$dmg"
    hdiutil create -quiet -volname "ZanCAD $VERSION" -srcfolder "$stage" -ov -format UDZO "$dmg"
    rm -rf "$stage"
    echo "== $dmg"
}

package_win() {
    local arch="${1:-x64}"
    local triple="win-$arch"
    local src="build/$triple"
    [ -f "$src/ZanCAD.exe" ] || { echo "missing $src/ZanCAD.exe (run tools/build_all.sh $triple)" >&2; exit 1; }
    local name="ZanCAD-$VERSION-$triple"
    local stage="$DIST/$name"
    rm -rf "$stage"
    mkdir -p "$stage/assets"
    cp "$src"/ZanCAD.exe "$stage/"
    cp "$src"/*.dll "$stage/" 2>/dev/null || true
    [ -f "$src/zancad-cli.exe" ] && cp "$src/zancad-cli.exe" "$stage/"
    [ -f "$src/zancad-update.exe" ] && cp "$src/zancad-update.exe" "$stage/"
    cp -R assets/lang "$stage/assets/"
    cp -R assets/examples "$stage/"
    docs "$stage/docs"
    rm -rf "$DIST/app/$triple"; mkdir -p "$DIST/app/$triple"; cp -R "$stage/." "$DIST/app/$triple/"
    (cd "$DIST" && rm -f "$name.zip" && zip -qr "$name.zip" "$name")
    rm -rf "$stage"
    echo "== $DIST/$name.zip"
}

package_linux() {
    local arch="${1:-x64}"
    local triple="linux-$arch"
    local src="build/$triple"
    [ -x "$src/ZanCAD" ] || { echo "missing $src/ZanCAD (run tools/build_all.sh $triple)" >&2; exit 1; }
    local name="ZanCAD-$VERSION-$triple"
    local stage="$DIST/$name"
    rm -rf "$stage"
    mkdir -p "$stage/assets"
    cp "$src/ZanCAD" "$stage/"
    [ -x "$src/zancad-cli" ] && cp "$src/zancad-cli" "$stage/"
    [ -x "$src/zancad-update" ] && cp "$src/zancad-update" "$stage/"
    cp -R assets/lang "$stage/assets/"
    cp -R assets/examples "$stage/"
    # 自动更新替换的是安装后的目录（~/.local/share/zancad），包含主程序、CLI、更新助手和语言包
    rm -rf "$DIST/app/$triple"; mkdir -p "$DIST/app/$triple"
    cp -R "$stage/ZanCAD" "$stage/assets" "$stage/examples" "$DIST/app/$triple/"
    [ -x "$stage/zancad-cli" ] && cp "$stage/zancad-cli" "$DIST/app/$triple/"
    [ -x "$stage/zancad-update" ] && cp "$stage/zancad-update" "$DIST/app/$triple/"
    if command -v sips >/dev/null 2>&1; then
        sips -z 256 256 assets/icon.png --out "$stage/zancad.png" >/dev/null
    else
        cp assets/icon.png "$stage/zancad.png"
    fi
    cat > "$stage/install.sh" <<'EOF'
#!/bin/sh
# Install ZanCAD for the current user (no root needed):
#   ~/.local/share/zancad/   program, CLI and language packs
#   ~/.local/bin/zancad      launcher (+ zancad-cli)
#   desktop menu entry and icon
set -e
here=$(cd "$(dirname "$0")" && pwd)
dest="${XDG_DATA_HOME:-$HOME/.local/share}/zancad"
mkdir -p "$dest" "$HOME/.local/bin" "${XDG_DATA_HOME:-$HOME/.local/share}/applications" \
         "${XDG_DATA_HOME:-$HOME/.local/share}/icons/hicolor/256x256/apps"
cp -R "$here/ZanCAD" "$here/assets" "$here/examples" "$dest/"
[ -f "$here/zancad-cli" ] && cp "$here/zancad-cli" "$dest/" && ln -sf "$dest/zancad-cli" "$HOME/.local/bin/zancad-cli"
[ -f "$here/zancad-update" ] && cp "$here/zancad-update" "$dest/"
ln -sf "$dest/ZanCAD" "$HOME/.local/bin/zancad"
cp "$here/zancad.png" "${XDG_DATA_HOME:-$HOME/.local/share}/icons/hicolor/256x256/apps/zancad.png"
cat > "${XDG_DATA_HOME:-$HOME/.local/share}/applications/zancad.desktop" <<DESK
[Desktop Entry]
Type=Application
Name=ZanCAD
Comment=2D & 3D CAD
Comment[zh_CN]=二维与三维 CAD
Exec=$dest/ZanCAD
Icon=zancad
Terminal=false
Categories=Graphics;Engineering;
DESK
echo "ZanCAD installed to $dest"
EOF
    chmod +x "$stage/install.sh"
    docs "$stage/docs"
    (cd "$DIST" && rm -f "$name.tar.gz" && COPYFILE_DISABLE=1 tar -czf "$name.tar.gz" "$name")
    rm -rf "$stage"
    echo "== $DIST/$name.tar.gz"
}

targets=("$@")
[ ${#targets[@]} -eq 0 ] && targets=(mac win linux)
for t in "${targets[@]}"; do
    case "$t" in
        mac|mac-arm64) package_mac ;;
        win|win-x64)   package_win x64 ;;
        win-arm64)     package_win arm64 ;;
        linux|linux-x64) package_linux x64 ;;
        linux-arm64)     package_linux arm64 ;;
        *) echo "unknown target: $t (mac|win|win-arm64|linux|linux-arm64)" >&2; exit 2 ;;
    esac
done
