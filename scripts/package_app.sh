#!/bin/zsh
set -euo pipefail

# ==============================================================================
# Plants vs. Zombies (2009 / GOTY 1:1) — Self-Contained macOS arm64 Packager
# Conforms to /Users/djf/develop/CS/Aexus-Game/OLD_GAMES_SPEC.md (Tier A)
# ==============================================================================

APP_NAME="Plants vs. Zombies"
APP_BUNDLE_NAME="Plants vs. Zombies.app"
APP_EXECUTABLE_NAME="PlantsVsZombies"
DEST_APP="/Applications/Plants vs. Zombies.app"
CLI_NAME="plants-vs-zombies"
CLI_DEST="$HOME/.local/bin/plants-vs-zombies"
BUNDLE_IDENTIFIER="com.oldgames.plants-vs-zombies"
APP_VERSION="${PVZ_APP_VERSION:-1.0.0}"
APP_BUILD="${PVZ_APP_BUILD:-1}"
LS_APP_CATEGORY="public.app-category.strategy-games"

SCRIPT_DIR="${0:A:h}"
PROJECT_ROOT="${SCRIPT_DIR:h}"
BUILD_DIR="${PVZ_BUILD_DIR:-$PROJECT_ROOT/build/release-arm64}"
STAGE_DIR="$PROJECT_ROOT/build/stage"
STAGE_APP="$STAGE_DIR/$APP_BUNDLE_NAME"

# Ensure Homebrew binaries are discoverable in clean non-interactive shells
export PATH="/opt/homebrew/bin:/opt/homebrew/sbin:/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin:${PATH:-}"

die() {
  print -u2 "ERROR: $*"
  exit 1
}

require_cmd() {
  local cmd="$1"
  command -v "$cmd" >/dev/null 2>&1 || die "Required tool not found in PATH: $cmd"
}

# ------------------------------------------------------------------------------
# [1/6] Validate toolchain, CMake source directory & original GOTY assets
# ------------------------------------------------------------------------------
print -r -- "[1/6] Validating toolchain, CMake source & original GOTY assets..."

for tool in cmake ninja otool install_name_tool codesign python3 plutil lipo strip ditto sips iconutil; do
  require_cmd "$tool"
done

CMAKE_SOURCE_DIR=""
if [[ -f "$PROJECT_ROOT/CMakeLists.txt" ]]; then
  CMAKE_SOURCE_DIR="$PROJECT_ROOT"
elif [[ -f "$PROJECT_ROOT/engine/CMakeLists.txt" ]]; then
  CMAKE_SOURCE_DIR="$PROJECT_ROOT/engine"
else
  die "CMakeLists.txt not found in $PROJECT_ROOT or $PROJECT_ROOT/engine"
fi

ASSETS_DIR=""
for candidate in \
  "${PVZ_ASSETS_DIR:-}" \
  "$PROJECT_ROOT/assets_orig" \
  "$PROJECT_ROOT/assets/orig" \
  "$PROJECT_ROOT/engine/assets_orig" \
  "$DEST_APP/Contents/Resources"
do
  if [[ -n "$candidate" && -f "$candidate/main.pak" && -d "$candidate/properties" ]]; then
    ASSETS_DIR="$candidate"
    break
  fi
done

[[ -n "$ASSETS_DIR" ]] || die "Original GOTY assets (main.pak + properties/) not found. Place them in $PROJECT_ROOT/assets_orig/ or set PVZ_ASSETS_DIR."
[[ -s "$ASSETS_DIR/main.pak" ]] || die "Found empty main.pak at $ASSETS_DIR/main.pak"

print -r -- "      CMake source : $CMAKE_SOURCE_DIR"
print -r -- "      GOTY assets  : $ASSETS_DIR"

# Derive monotonic build number from engine git history if available
if [[ -z "${PVZ_APP_BUILD:-}" && -d "$PROJECT_ROOT/engine/.git" ]]; then
  git_count="$(git -C "$PROJECT_ROOT/engine" rev-list --count HEAD 2>/dev/null || true)"
  if [[ "$git_count" =~ '^[0-9]+$' ]]; then
    APP_BUILD="$git_count"
  fi
fi

# ------------------------------------------------------------------------------
# [2/6] Configure & build native arm64 Release binary (CMake + Ninja)
# ------------------------------------------------------------------------------
print -r -- "[2/6] Configuring & building native arm64 Release binary (CMake + Ninja)..."

mkdir -p "$BUILD_DIR"

if [[ "${PVZ_SKIP_BUILD:-0}" != "1" ]]; then
  # Auto-heal stale CMakeCache if switching between engine/ and root CMakeLists.txt
  if [[ -f "$BUILD_DIR/CMakeCache.txt" ]]; then
    cached_src="$(grep -E '^CMAKE_HOME_DIRECTORY:INTERNAL=' "$BUILD_DIR/CMakeCache.txt" | cut -d= -f2- || true)"
    if [[ -n "$cached_src" && "${cached_src:A}" != "${CMAKE_SOURCE_DIR:A}" ]]; then
      print -r -- "      CMake source changed ($cached_src -> $CMAKE_SOURCE_DIR), cleaning $BUILD_DIR..."
      rm -rf "$BUILD_DIR"
      mkdir -p "$BUILD_DIR"
    fi
  fi

  local_cmake_args=(
    -G Ninja
    -S "$CMAKE_SOURCE_DIR"
    -B "$BUILD_DIR"
    -DCMAKE_BUILD_TYPE=Release
    -DCMAKE_OSX_ARCHITECTURES=arm64
    -DCMAKE_OSX_DEPLOYMENT_TARGET=14.0
    -DCMAKE_PREFIX_PATH="/opt/homebrew;/opt/homebrew/opt/jpeg-turbo;/opt/homebrew/opt/libpng;/opt/homebrew/opt/libopenmpt;/opt/homebrew/opt/sdl3;/opt/homebrew/opt/sdl3_mixer"
    -DPVZ_MACOS_EXTENSIONS=ON
    -DDO_FIX_BUGS=ON
  )
  if [[ -n "${PVZ_EXTRA_CMAKE_ARGS:-}" ]]; then
    # Split space-delimited extra CMake flags safely in zsh
    local_cmake_args+=(${=PVZ_EXTRA_CMAKE_ARGS})
  fi
  cmake "${local_cmake_args[@]}"
  cmake --build "$BUILD_DIR" --parallel "$(sysctl -n hw.ncpu 2>/dev/null || echo 8)"
fi

BUILT_BIN=""
for bin_candidate in \
  "$BUILD_DIR/$APP_EXECUTABLE_NAME" \
  "$BUILD_DIR/pvz-portable" \
  "$BUILD_DIR/Plants vs. Zombies" \
  "$BUILD_DIR/engine/pvz-portable"
do
  if [[ -x "$bin_candidate" && -f "$bin_candidate" ]]; then
    BUILT_BIN="$bin_candidate"
    break
  fi
done
[[ -n "$BUILT_BIN" ]] || die "Compiled executable not found in $BUILD_DIR"

ARCHS="$(lipo -archs "$BUILT_BIN" 2>/dev/null || true)"
[[ "$ARCHS" == *arm64* ]] || die "Expected arm64 binary, got architectures: $ARCHS ($BUILT_BIN)"
print -r -- "      Built binary : $BUILT_BIN ($ARCHS)"

# ------------------------------------------------------------------------------
# [3/6] Generate & stage flagship AppIcon (1024px + AppIcon.icns)
# ------------------------------------------------------------------------------
print -r -- "[3/6] Generating & staging flagship AppIcon (1024px + AppIcon.icns)..."

ICON_ICNS="$PROJECT_ROOT/assets/AppIcon.icns"
ICON_PNG="$PROJECT_ROOT/assets/icon_1024.png"
mkdir -p "$PROJECT_ROOT/assets"

if [[ "${PVZ_REBUILD_ICON:-0}" == "1" || ! -f "$ICON_ICNS" || ! -f "$ICON_PNG" ]]; then
  if [[ -f "$PROJECT_ROOT/scripts/build_appicon.py" ]]; then
    print -r -- "      Running scripts/build_appicon.py with original main.pak sprites..."
    mkdir -p "$STAGE_DIR"
    python3 "$PROJECT_ROOT/scripts/build_appicon.py" \
      --pak "$ASSETS_DIR/main.pak" \
      --assets-dir "$ASSETS_DIR" \
      --out "$ICON_PNG" \
      --size 1024 \
      --iconset-dir "$STAGE_DIR/AppIcon.iconset" \
      --icns "$ICON_ICNS"
    rm -rf "$STAGE_DIR/AppIcon.iconset"
  fi
fi

# Locate generated icon_1024.png / AppIcon.icns in common output locations
for p in "$ICON_PNG" "$PROJECT_ROOT/build/icon_1024.png" "$PROJECT_ROOT/engine/icon.png"; do
  if [[ ! -f "$ICON_PNG" && -f "$p" ]]; then
    cp -f "$p" "$ICON_PNG"
  fi
done

if [[ ! -f "$ICON_ICNS" && -f "$ICON_PNG" ]]; then
  print -r -- "      Building AppIcon.icns from $ICON_PNG via sips + iconutil..."
  tmp_iconset="$STAGE_DIR/AppIcon.iconset"
  rm -rf "$tmp_iconset"
  mkdir -p "$tmp_iconset"
  sips -z 16 16     "$ICON_PNG" --out "$tmp_iconset/icon_16x16.png"      >/dev/null
  sips -z 32 32     "$ICON_PNG" --out "$tmp_iconset/icon_16x16@2x.png"   >/dev/null
  sips -z 32 32     "$ICON_PNG" --out "$tmp_iconset/icon_32x32.png"      >/dev/null
  sips -z 64 64     "$ICON_PNG" --out "$tmp_iconset/icon_32x32@2x.png"   >/dev/null
  sips -z 128 128   "$ICON_PNG" --out "$tmp_iconset/icon_128x128.png"    >/dev/null
  sips -z 256 256   "$ICON_PNG" --out "$tmp_iconset/icon_128x128@2x.png" >/dev/null
  sips -z 256 256   "$ICON_PNG" --out "$tmp_iconset/icon_256x256.png"    >/dev/null
  sips -z 512 512   "$ICON_PNG" --out "$tmp_iconset/icon_256x256@2x.png" >/dev/null
  sips -z 512 512   "$ICON_PNG" --out "$tmp_iconset/icon_512x512.png"    >/dev/null
  sips -z 1024 1024 "$ICON_PNG" --out "$tmp_iconset/icon_512x512@2x.png" >/dev/null
  iconutil -c icns "$tmp_iconset" -o "$ICON_ICNS"
  rm -rf "$tmp_iconset"
fi

[[ -s "$ICON_ICNS" ]] || die "AppIcon.icns missing after icon build step"

# ------------------------------------------------------------------------------
# [4/6] Assemble self-contained .app bundle & relocate arm64 dylibs
# ------------------------------------------------------------------------------
print -r -- "[4/6] Assembling self-contained .app bundle & relocating arm64 dylibs..."

rm -rf "$STAGE_APP"
mkdir -p \
  "$STAGE_APP/Contents/MacOS" \
  "$STAGE_APP/Contents/Frameworks" \
  "$STAGE_APP/Contents/Resources"

# Copy and strip main executable
cp -f "$BUILT_BIN" "$STAGE_APP/Contents/MacOS/$APP_EXECUTABLE_NAME"
chmod 755 "$STAGE_APP/Contents/MacOS/$APP_EXECUTABLE_NAME"
strip -x "$STAGE_APP/Contents/MacOS/$APP_EXECUTABLE_NAME" 2>/dev/null || true

# Copy icon assets
cp -f "$ICON_ICNS" "$STAGE_APP/Contents/Resources/AppIcon.icns"
if [[ -f "$ICON_PNG" ]]; then
  cp -f "$ICON_PNG" "$STAGE_APP/Contents/Resources/icon_1024.png"
fi

# Copy 100% original GOTY assets (main.pak + properties/) into Contents/Resources/
# Note: SDL3 SDL_GetBasePath() returns Contents/Resources/ for macOS .app bundles.
cp -f "$ASSETS_DIR/main.pak" "$STAGE_APP/Contents/Resources/main.pak"
rm -rf "$STAGE_APP/Contents/Resources/properties"
ditto "$ASSETS_DIR/properties" "$STAGE_APP/Contents/Resources/properties"

# Write PkgInfo
printf 'APPL????' > "$STAGE_APP/Contents/PkgInfo"

# Write standard Info.plist (explicit literal keys for Old Games Hub Tier A discovery)
cat > "$STAGE_APP/Contents/Info.plist" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleDevelopmentRegion</key>
  <string>en</string>
  <key>CFBundleDisplayName</key>
  <string>Plants vs. Zombies</string>
  <key>CFBundleExecutable</key>
  <string>PlantsVsZombies</string>
  <key>CFBundleIconFile</key>
  <string>AppIcon</string>
  <key>CFBundleIdentifier</key>
  <string>com.oldgames.plants-vs-zombies</string>
  <key>CFBundleInfoDictionaryVersion</key>
  <string>6.0</string>
  <key>CFBundleName</key>
  <string>Plants vs. Zombies</string>
  <key>CFBundlePackageType</key>
  <string>APPL</string>
  <key>CFBundleShortVersionString</key>
  <string>${APP_VERSION}</string>
  <key>CFBundleVersion</key>
  <string>${APP_BUILD}</string>
  <key>LSApplicationCategoryType</key>
  <string>public.app-category.strategy-games</string>
  <key>LSMinimumSystemVersion</key>
  <string>14.0</string>
  <key>NSHighResolutionCapable</key>
  <true/>
  <key>NSPrincipalClass</key>
  <string>NSApplication</string>
  <key>NSSupportsAutomaticGraphicsSwitching</key>
  <true/>
</dict>
</plist>
EOF

plutil -lint "$STAGE_APP/Contents/Info.plist" >/dev/null

# Pure-native zero-external-dependency Mach-O recursive dylib relocator
python3 - "$STAGE_APP/Contents/MacOS/$APP_EXECUTABLE_NAME" "$STAGE_APP/Contents/Frameworks" <<'PYEOF'
import os
import re
import shutil
import stat
import subprocess
import sys
from collections import deque

main_bin = os.path.abspath(sys.argv[1])
frameworks_dir = os.path.abspath(sys.argv[2])
os.makedirs(frameworks_dir, exist_ok=True)

SYSTEM_PREFIXES = (
    "/System/Library/",
    "/usr/lib/",
)

FALLBACK_SEARCH_DIRS = [
    "/opt/homebrew/lib",
    "/usr/local/lib",
]
if os.path.isdir("/opt/homebrew/opt"):
    for entry in sorted(os.listdir("/opt/homebrew/opt")):
        lib_dir = os.path.join("/opt/homebrew/opt", entry, "lib")
        if os.path.isdir(lib_dir):
            FALLBACK_SEARCH_DIRS.append(lib_dir)

def run_checked(cmd):
    res = subprocess.run(cmd, capture_output=True, text=True)
    if res.returncode != 0:
        raise RuntimeError(f"Command failed ({res.returncode}): {' '.join(cmd)}\n{res.stderr.strip()}")
    return res.stdout

def get_dylib_id(macho_path):
    out = run_checked(["otool", "-D", macho_path]).splitlines()
    if len(out) >= 2:
        return out[1].strip()
    return None

def get_deps(macho_path):
    out = run_checked(["otool", "-L", macho_path])
    own_id = get_dylib_id(macho_path)
    deps = []
    lines = out.splitlines()
    for line in lines[1:]:
        line = line.strip()
        if not line:
            continue
        m = re.match(r"^(.+?)\s+\(compatibility version", line)
        if m:
            dep = m.group(1)
            if own_id and dep == own_id:
                continue
            deps.append(dep)
    return deps

def get_rpaths(macho_path):
    out = run_checked(["otool", "-l", macho_path])
    rpaths = []
    lines = out.splitlines()
    for i, line in enumerate(lines):
        if "cmd LC_RPATH" in line:
            for j in range(i + 1, min(i + 6, len(lines))):
                m = re.search(r"path\s+(.+?)\s+\(offset", lines[j])
                if m:
                    rpaths.append(m.group(1))
                    break
    return rpaths

def is_system_lib(dep):
    return dep.startswith(SYSTEM_PREFIXES)

def resolve_dep_path(dep, loader_path, loader_rpaths, exec_dir):
    if os.path.isabs(dep) and os.path.exists(dep):
        return os.path.realpath(dep)
    if dep.startswith("@loader_path/"):
        rel = dep[len("@loader_path/"):]
        cand = os.path.join(os.path.dirname(loader_path), rel)
        if os.path.exists(cand):
            return os.path.realpath(cand)
    if dep.startswith("@executable_path/"):
        rel = dep[len("@executable_path/"):]
        cand = os.path.join(exec_dir, rel)
        if os.path.exists(cand):
            return os.path.realpath(cand)
    if dep.startswith("@rpath/"):
        rel = dep[len("@rpath/"):]
        for rp in loader_rpaths:
            expanded = rp
            if expanded.startswith("@loader_path"):
                expanded = os.path.join(os.path.dirname(loader_path), expanded[len("@loader_path"):].lstrip("/"))
            elif expanded.startswith("@executable_path"):
                expanded = os.path.join(exec_dir, expanded[len("@executable_path"):].lstrip("/"))
            cand = os.path.join(expanded, rel)
            if os.path.exists(cand):
                return os.path.realpath(cand)
        for d in FALLBACK_SEARCH_DIRS:
            cand = os.path.join(d, rel)
            if os.path.exists(cand):
                return os.path.realpath(cand)
    # Final basename fallback in Homebrew dirs
    base = os.path.basename(dep)
    for d in FALLBACK_SEARCH_DIRS:
        cand = os.path.join(d, base)
        if os.path.exists(cand):
            return os.path.realpath(cand)
    raise FileNotFoundError(f"Unable to resolve dylib '{dep}' required by '{loader_path}'")

exec_dir = os.path.dirname(main_bin)
# Map canonical realpath -> bundled filename inside Contents/Frameworks
real_to_bundled = {}
# Track (macho_in_bundle, original_source_path) to process
queue = deque([(main_bin, main_bin)])
processed = set()

while queue:
    target_path, orig_path = queue.popleft()
    if target_path in processed:
        continue
    processed.add(target_path)

    orig_rpaths = get_rpaths(orig_path)
    deps = get_deps(target_path)
    is_dylib = (target_path != main_bin)

    # Ensure writable for install_name_tool
    st = os.stat(target_path)
    os.chmod(target_path, st.st_mode | stat.S_IWUSR)

    if is_dylib:
        base_name = os.path.basename(target_path)
        run_checked(["install_name_tool", "-id", f"@rpath/{base_name}", target_path])

    for dep in deps:
        if is_system_lib(dep):
            continue
        # Skip self-ID entry (first line of dylib otool -L)
        if is_dylib and (dep == f"@rpath/{os.path.basename(target_path)}" or os.path.basename(dep) == os.path.basename(target_path)):
            # Verify whether it's self by checking realpath if absolute
            if dep.startswith("@rpath/") or (os.path.isabs(dep) and os.path.exists(dep) and os.path.realpath(dep) == os.path.realpath(orig_path)):
                continue

        resolved = resolve_dep_path(dep, orig_path, orig_rpaths, exec_dir)
        if resolved in real_to_bundled:
            bundled_name = real_to_bundled[resolved]
        else:
            # Preserve the requested soname basename to match ABI expectations
            bundled_name = os.path.basename(dep)
            dest_path = os.path.join(frameworks_dir, bundled_name)
            if os.path.exists(dest_path):
                # Collision with distinct library: disambiguate using resolved filename
                bundled_name = os.path.basename(resolved)
                dest_path = os.path.join(frameworks_dir, bundled_name)
            shutil.copy2(resolved, dest_path)
            os.chmod(dest_path, 0o755)
            real_to_bundled[resolved] = bundled_name
            queue.append((dest_path, resolved))

        new_ref = f"@rpath/{bundled_name}"
        if dep != new_ref:
            run_checked(["install_name_tool", "-change", dep, new_ref, target_path])

    # Clean non-portable rpaths and inject bundle-relative rpaths
    current_rpaths = get_rpaths(target_path)
    desired_rpath = "@loader_path" if is_dylib else "@executable_path/../Frameworks"
    for rp in current_rpaths:
        if rp != desired_rpath:
            subprocess.run(["install_name_tool", "-delete_rpath", rp, target_path], capture_output=True)
    if desired_rpath not in get_rpaths(target_path):
        run_checked(["install_name_tool", "-add_rpath", desired_rpath, target_path])

# Static verification: ensure zero external non-system references remain and every @rpath exists
leaks = []
for macho in [main_bin] + [os.path.join(frameworks_dir, f) for f in sorted(os.listdir(frameworks_dir)) if f.endswith(".dylib")]:
    for dep in get_deps(macho):
        if is_system_lib(dep):
            continue
        if dep.startswith("@rpath/"):
            expected = os.path.join(frameworks_dir, dep[len("@rpath/"):])
            if not os.path.exists(expected):
                leaks.append((os.path.basename(macho), f"{dep} (missing in Contents/Frameworks)"))
            continue
        leaks.append((os.path.basename(macho), dep))

if leaks:
    details = "\n".join(f"  - {m} -> {d}" for m, d in leaks)
    raise RuntimeError(f"Unrelocated external dylib references detected:\n{details}")

print(f"      Relocated {len(real_to_bundled)} dylib(s) into Contents/Frameworks/ (0 external leaks)")
PYEOF

# ------------------------------------------------------------------------------
# [5/6] Ad-hoc code sign bundle & install to /Applications
# ------------------------------------------------------------------------------
print -r -- "[5/6] Ad-hoc code signing bundle & installing to $DEST_APP..."

# Sign bundled frameworks individually first, then main binary, then deep-sign the .app bundle
xattr -cr "$STAGE_APP" 2>/dev/null || true
for dylib in "$STAGE_APP"/Contents/Frameworks/*.dylib(N); do
  codesign --force --sign - --timestamp=none "$dylib"
done
codesign --force --sign - --timestamp=none "$STAGE_APP/Contents/MacOS/$APP_EXECUTABLE_NAME"
codesign --force --deep --sign - --timestamp=none "$STAGE_APP"
codesign --verify --deep --strict "$STAGE_APP"

# Atomically replace existing /Applications bundle via staging sibling
TMP_DEST="${DEST_APP}.staging.$$"
rm -rf "$TMP_DEST"
ditto "$STAGE_APP" "$TMP_DEST"
rm -rf "$DEST_APP"
mv "$TMP_DEST" "$DEST_APP"
xattr -cr "$DEST_APP" 2>/dev/null || true
codesign --verify --deep --strict "$DEST_APP"

# ------------------------------------------------------------------------------
# [6/6] Install CLI wrapper to ~/.local/bin/plants-vs-zombies
# ------------------------------------------------------------------------------
print -r -- "[6/6] Installing CLI wrapper to $CLI_DEST..."

[[ -f "$PROJECT_ROOT/scripts/cli_wrapper.sh" ]] || die "Missing $PROJECT_ROOT/scripts/cli_wrapper.sh"
mkdir -p "$(dirname "$CLI_DEST")"

python3 - "$PROJECT_ROOT/scripts/cli_wrapper.sh" "$CLI_DEST" "$PROJECT_ROOT" <<'PYEOF'
import os
import sys

src, dst, root = sys.argv[1], sys.argv[2], sys.argv[3]
with open(src, "r", encoding="utf-8") as f:
    content = f.read()
content = content.replace("__PVZ_PROJECT_ROOT__", root)
with open(dst, "w", encoding="utf-8") as f:
    f.write(content)
os.chmod(dst, 0o755)
PYEOF

print -r -- "Done!"
print -r -- "  App Bundle : $DEST_APP"
print -r -- "  CLI Binary : $CLI_DEST"
print -r -- "  Identifier : $BUNDLE_IDENTIFIER (v${APP_VERSION}, build ${APP_BUILD})"
