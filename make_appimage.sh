#!/bin/bash
# Machlator-<version>-aarch64.AppImage from an installed Machlator (make_dist.sh + install_launcher.sh), on the
# device itself (Linux aarch64, glibc): everything the launcher and the runtime need, in one file:
#   usr/bin        machlator-run, 7z (DMG / PKG installs)
#   usr/lib        libmachlator + lsfg / vkhook / Vela FSR 4 provider, LLVM libc++, and every shared library they,
#                  Python, Qt and SDL3 load that is not part of the base system (see EXCLUDE)
#   usr/share      vela-fsr4-assets (FSR 4 networks and shaders: FSR 4 runs on the GPU without Vela installed)
#   usr/python     Python 3 (interpreter, standard library) and the launcher's packages (PySide6, Pillow, ...)
#   usr/launcher   the launcher
# Not inside (system parts): the GPU driver and Vulkan loader, glibc, gamescope, MangoHud, the Steam client and, for
# FSR 4 on the NPU, Vela's NPU layer (used when installed).
# Usage: tools/make_appimage.sh [installed folder] [output folder]
set -euo pipefail
src="$(readlink -f "${1:-$HOME/Applications/Machlator}")"
out="$(readlink -f "${2:-$PWD}")"
here="$(cd "$(dirname "$0")" && pwd)"
appimagetool="${APPIMAGETOOL:-$(command -v appimagetool || echo "$HOME/Projects/tlou-arm/dist/cache/appimagetool-aarch64.AppImage")}"
pyver="${PYVER:-3.14}"
pybin="$(readlink -f "$(command -v python$pyver)")"
pystd="$(dirname "$("$pybin" -c 'import os; print(os.__file__)')")"
pylib="$(ldd "$pybin" | awk '/libpython/{print $3}')"
plat="$("$pybin" -c 'import sys; print(sys.platlibdir)')"  # lib64 on Fedora

work="$(mktemp -d /var/tmp/machlator-appimage.XXXXXX)"
trap 'rm -rf "$work"' EXIT
app="$work/Machlator.AppDir"
u="$app/usr"
mkdir -p "$u/bin" "$u/lib" "$u/share" "$u/python/bin" "$u/python/lib"

echo "== Machlator"
install -m 0755 "$src/bin/machlator-run" "$u/bin/"
for f in "$src"/lib/*.so*; do
    case "$f" in *.bak*) continue ;; esac
    install -m 0755 "$f" "$u/lib/"
done
cp -aL "$src/share/vela-fsr4-assets" "$u/share/vela-fsr4-assets"
cp -a "$src/launcher" "$u/launcher"
find "$u/launcher" \( -name __pycache__ -o -name '*.bak*' \) -prune -exec rm -rf {} +
cp "$src/VERSION" "$src/machlator-icon.png" "$u/"
version="$(sed 's/ .*//' "$src/VERSION")"
install -m 0755 "$(command -v 7z)" "$u/bin/7z"

echo "== Python $pyver ($pybin)"
install -m 0755 "$pybin" "$u/python/bin/python3"
install -m 0755 "$(readlink -f "$pylib")" "$u/python/lib/$(basename "$pylib")"
mkdir -p "$u/python/$plat/python$pyver"
( cd "$pystd" && tar cf - --exclude=__pycache__ --exclude=site-packages --exclude=test --exclude=tests \
    --exclude=idlelib --exclude=tkinter --exclude=turtledemo --exclude=ensurepip --exclude='lib2to3' . ) |
    ( cd "$u/python/$plat/python$pyver" && tar xf - )
site="$u/python/$plat/python$pyver/site-packages"
mkdir -p "$site"
( cd "$src/venv/lib/python$pyver/site-packages" && tar cf - --exclude=__pycache__ --exclude='pip' \
    --exclude='pip-*' --exclude='_distutils_hack' --exclude='setuptools*' . ) | ( cd "$site" && tar xf - )

echo "== PySide6: only what a Widgets app uses"
q="$site/PySide6"
rm -rf "$q"/Qt/qml "$q"/Qt/metatypes "$q"/Qt/libexec "$q"/Qt/resources "$q"/include "$q"/typesystems "$q"/glue \
       "$q"/scripts "$q"/examples "$q"/doc
for f in designer assistant linguist lrelease lupdate qmlformat qmllint qmlls qmltestrunner qmlcachegen \
         qmlimportscanner qmltyperegistrar rcc uic balsam balsamui svgtoqml lottietoqml; do
    rm -f "$q/$f"
done
keep='Core|Gui|Widgets|Svg|SvgWidgets|DBus|Network|OpenGL|OpenGLWidgets|XcbQpa|WaylandClient|Wl[A-Za-z]*|EglFS[A-Za-z]*|Concurrent'
for f in "$q"/Qt/lib/libQt6*.so*; do
    n="$(basename "$f" | sed -E 's/^libQt6([A-Za-z0-9]+)\.so.*/\1/')"
    [[ "$n" =~ ^($keep)$ ]] || rm -f "$f"
done
for f in "$q"/Qt*.abi3.so "$q"/Qt*.pyi; do
    n="$(basename "$f" | sed -E 's/^Qt([A-Za-z0-9]+)\..*/\1/')"
    [[ "$n" =~ ^(Core|Gui|Widgets|Svg|SvgWidgets|DBus|Network|OpenGL|OpenGLWidgets|Concurrent)$ ]] || rm -f "$f"
done
for d in qmltooling qmllint designer sqldrivers sceneparsers geometryloaders renderers assetimporters \
         printsupport webview position canbus help networkinformation; do
    rm -rf "$q/Qt/plugins/$d"
done
rm -f "$q"/libpyside6qml*  # QML bindings: Qml is not bundled
find "$q/Qt/translations" -type f ! -name 'qtbase_*' -delete 2>/dev/null || true
# Plugins that link a library removed above (Quick-based ones) would only fail to load: remove them.
for f in $(find "$q/Qt/plugins" -name '*.so'); do
    if LD_LIBRARY_PATH="$q/Qt/lib" ldd "$f" 2>/dev/null | grep -q 'libQt6.*not found'; then rm -f "$f"; fi
done

echo "== shared libraries"
# The base system (glibc, the C++ runtime of the system's GPU driver, the GPU / display / audio stacks, fonts):
# taken from the machine the AppImage runs on.
EXCLUDE='^(libQt6.*|libpyside6.*|libshiboken6.*|ld-linux.*|libc|libm|libdl|libpthread|librt|libresolv|libutil|libnsl|libanl|libmvec|libBrokenLocale|libcrypt|libgcc_s|libstdc\+\+|libGL|libGLX|libGLdispatch|libOpenGL|libEGL|libGLESv2|libglapi|libgbm|libdrm.*|libvulkan|libwayland-.*|libX11|libX11-xcb|libxcb|libxcb-.*|libXext|libXrender|libXi|libXfixes|libXau|libXdmcp|libXcursor|libXrandr|libxshmfence|libasound|libpulse.*|libpipewire.*|libjack|libsystemd|libudev|libdbus-1|libfontconfig|libfreetype|libharfbuzz|libexpat|libz|libuuid|libblkid|libmount|libselinux|libcap|libgssapi_krb5|libkrb5|libk5crypto|libkrb5support|libcom_err|libkeyutils)\.so'
scan() { find "$u" -type f \( -name '*.so*' -o -path "$u/bin/*" -o -path "$u/python/bin/*" \) -print0 |
         xargs -0 -n1 sh -c 'file -b "$0" | grep -q ELF && echo "$0"' ; }
search="$u/lib:$u/python/lib:$q/Qt/lib:$q:$site/pillow.libs:$site/Cryptodome"
for elf in $(scan); do  # ldd lists the whole tree of each file, so one pass is enough
    LD_LIBRARY_PATH="$search" ldd "$elf" 2>/dev/null | awk '/=> \//{print $1" "$3}'
done | sort -u | while read -r name path; do
    [[ "$name" =~ $EXCLUDE ]] && continue
    case "$path" in "$app"/*) continue ;; esac
    [ -e "$u/lib/$name" ] && continue
    cp -L "$path" "$u/lib/$name"
    echo "  + $name"
done
missing="$(for elf in $(scan); do LD_LIBRARY_PATH="$search" ldd "$elf" 2>/dev/null | grep 'not found' || true; done |
           sort -u)"
[ -z "$missing" ] || { echo "missing libraries:"; echo "$missing"; }
# SDL3 (controller input, loaded by name with ctypes)
sdl="$(ldconfig -p | awk '/libSDL3\.so\.0 /{print $NF; exit}')"
[ -e "$u/lib/libSDL3.so.0" ] || cp -L "${sdl:-/usr/lib64/libSDL3.so.0}" "$u/lib/libSDL3.so.0"
SDLDEPS="$(ldd "$u/lib/libSDL3.so.0" | awk '/=> \//{print $1" "$3}')"
while read -r name path; do
    [ -z "$name" ] && continue
    [[ "$name" =~ $EXCLUDE ]] || [ -e "$u/lib/$name" ] || cp -L "$path" "$u/lib/$name"
done <<< "$SDLDEPS"

echo "== AppRun, desktop entry, icon, notices"
cat > "$app/AppRun" <<'RUN'
#!/bin/bash
# Machlator AppImage: machlator [--fullscreen] | machlator --play <bundle id>
here="$(dirname "$(readlink -f "$0")")"
u="$here/usr"
export MACHLATOR_APPDIR="$here"
export PYTHONHOME="$u/python"
export PYTHONPATH="$u/launcher"
export PYTHONNOUSERSITE=1
export PYTHONDONTWRITEBYTECODE=1
export PATH="$u/bin:$PATH"
export LD_LIBRARY_PATH="$u/lib:$u/python/lib${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"
export QT_PLUGIN_PATH="$u/python/PLAT/PYVER/site-packages/PySide6/Qt/plugins"
exec "$u/python/bin/python3" -s -m machlator_launcher "$@"
RUN
sed -i "s/PYVER/python$pyver/; s/PLAT/$plat/" "$app/AppRun"
chmod 0755 "$app/AppRun"
cat > "$app/machlator.desktop" <<'DESK'
[Desktop Entry]
Type=Application
Name=Machlator
Comment=macOS arm64 games on Linux arm64
Exec=machlator
Icon=machlator
Categories=Game;
Terminal=false
StartupWMClass=machlator
DESK
cp "$src/machlator-icon.png" "$app/machlator.png"
ln -s machlator.png "$app/.DirIcon"
mkdir -p "$u/share/licenses"
[ -d "$here/licenses" ] && cp -r "$here/licenses/." "$u/share/licenses/"

chmod -R a+rX "$app"

echo "== check: the launcher starts from the AppDir"
QT_QPA_PLATFORM=offscreen timeout 60 "$app/AppRun" --selftest

echo "== pack"
du -sh "$app"
name="Machlator-${version}-aarch64.AppImage"
ARCH=aarch64 "$appimagetool" --appimage-extract-and-run --comp zstd --no-appstream "$app" "$out/$name" >/dev/null
ls -la "$out/$name"
