#!/bin/zsh
set -euo pipefail

# Plants vs. Zombies (2009 / GOTY 1:1) — Native macOS CLI Wrapper
# Installed to: ~/.local/bin/plants-vs-zombies
# Conforms to OLD_GAMES_SPEC.md & Discussion/spec/T05_packaging_spec.md

APP_BUNDLE="${PVZ_APP_BUNDLE:-/Applications/Plants vs. Zombies.app}"
APP_RESOURCES="$APP_BUNDLE/Contents/Resources"
PROJECT_ROOT="${PVZ_PROJECT_ROOT:-__PVZ_PROJECT_ROOT__}"

resolve_app_binary() {
  if [[ -n "${PVZ_APP_BINARY:-}" && -x "${PVZ_APP_BINARY}" ]]; then
    print -r -- "${PVZ_APP_BINARY}"
    return 0
  fi
  local candidates=(
    "$APP_BUNDLE/Contents/MacOS/PlantsVsZombies"
    "$APP_BUNDLE/Contents/MacOS/Plants vs. Zombies"
    "$APP_BUNDLE/Contents/MacOS/pvz-portable"
  )
  if [[ -d "$PROJECT_ROOT" ]]; then
    candidates+=(
      "$PROJECT_ROOT/build/release-arm64/PlantsVsZombies"
      "$PROJECT_ROOT/build/release-arm64/pvz-portable"
      "$PROJECT_ROOT/build-arm64/pvz-portable"
      "$PROJECT_ROOT/engine/build/pvz-portable"
    )
  fi
  local c
  for c in "${candidates[@]}"; do
    if [[ -x "$c" ]]; then
      print -r -- "$c"
      return 0
    fi
  done
  return 1
}

resolve_abs_path() {
  local target="$1"
  python3 -c 'import os, sys; print(os.path.abspath(os.path.expanduser(sys.argv[1])))' "$target"
}

print_help() {
  cat <<'EOF'
Plants vs. Zombies (2009 / GOTY 1:1) — macOS arm64 CLI

Usage:
  plants-vs-zombies                          Launch the game
  plants-vs-zombies <stage_or_mode>          Launch directly into any stage or mode:
                                               1-1 .. 5-10 | zombotany .. final-boss |
                                               vasebreaker-1..endless | izombie-1..endless |
                                               survival-day..survival-pool-endless |
                                               zen-garden | mushroom-garden | aquarium-garden |
                                               tree-of-wisdom | dave-shop | almanac
  plants-vs-zombies --stage <slug> [--cheats <csv>] [--endless-flags <N>] [--trainer]
                                             Jump to stage with live cheats / custom Endless flags
  plants-vs-zombies --self-test              Silent headless health check (exit 0)
  plants-vs-zombies verify-cheats            Headless assertion suite for all live cheats & Stage Picker
  plants-vs-zombies verify-modes [args...]   Headless 107-stage/mode zero-crash verification
  plants-vs-zombies list-stages [--json]     List all 111 jumpable StageCatalog targets
  plants-vs-zombies snapshot --scene <name> --out <path.png> [--scale <N>] [--cheats <csv>]
                                             Offscreen @Nx PNG capture (default scale=2)
  plants-vs-zombies snapshot-panel [--tab 0..4|all] --out <path_or_dir> [--scale <N>]
                                             Offscreen @Nx PNG capture of floating Trainer NSPanel
  plants-vs-zombies render-icon --out <path.png> [--size <N>] [--rebuild]
                                             Render 1024px (or custom size) flagship icon PNG
  plants-vs-zombies simulate [args...]       Headless combat & level simulation check
  plants-vs-zombies audio-check [args...]    Silent .mo3 music & .ogg SFX decode check
  plants-vs-zombies bench [args...]          Headless frame-time & FPS benchmark
  plants-vs-zombies --version                Print version info
  plants-vs-zombies --help                   Show this help message
EOF
}

cmd_render_icon() {
  local out_path=""
  local size="1024"
  local rebuild="0"

  while [[ $# -gt 0 ]]; do
    case "$1" in
      --out|-o)
        [[ $# -ge 2 ]] || { print -u2 "Error: --out requires a file path"; exit 2; }
        out_path="$2"
        shift 2
        ;;
      --size|-s)
        [[ $# -ge 2 ]] || { print -u2 "Error: --size requires an integer"; exit 2; }
        size="$2"
        shift 2
        ;;
      --rebuild)
        rebuild="1"
        shift
        ;;
      --help|-h)
        print_help
        exit 0
        ;;
      *)
        print -u2 "Error: unknown option for render-icon: $1"
        exit 2
        ;;
    esac
  done

  if [[ -z "$out_path" ]]; then
    print -u2 "Error: render-icon requires --out <path.png>"
    exit 2
  fi
  if ! [[ "$size" =~ '^[0-9]+$' ]] || (( size < 16 || size > 4096 )); then
    print -u2 "Error: --size must be an integer between 16 and 4096 (got: $size)"
    exit 2
  fi

  local abs_out
  abs_out="$(resolve_abs_path "$out_path")"
  mkdir -p "$(dirname "$abs_out")"

  local cached_icon=""
  if [[ "$rebuild" == "0" ]]; then
    if [[ -f "$APP_RESOURCES/icon_1024.png" ]]; then
      cached_icon="$APP_RESOURCES/icon_1024.png"
    elif [[ -d "$PROJECT_ROOT" && -f "$PROJECT_ROOT/assets/icon_1024.png" ]]; then
      cached_icon="$PROJECT_ROOT/assets/icon_1024.png"
    fi
  fi

  if [[ -n "$cached_icon" ]]; then
    if [[ "$size" == "1024" ]]; then
      cp -f "$cached_icon" "$abs_out"
    else
      sips -z "$size" "$size" "$cached_icon" --out "$abs_out" >/dev/null
    fi
    print -r -- "Rendered icon (${size}x${size}): $abs_out"
    return 0
  fi

  local icon_script="$PROJECT_ROOT/scripts/build_appicon.py"
  if [[ -f "$icon_script" ]]; then
    local pak_path=""
    if [[ -f "$APP_RESOURCES/main.pak" ]]; then
      pak_path="$APP_RESOURCES/main.pak"
    elif [[ -f "$PROJECT_ROOT/assets_orig/main.pak" ]]; then
      pak_path="$PROJECT_ROOT/assets_orig/main.pak"
    fi
    local py_args=("$icon_script" "--out" "$abs_out" "--size" "$size")
    if [[ -n "$pak_path" ]]; then
      py_args+=("--pak" "$pak_path")
      py_args+=("--assets-dir" "$(dirname "$pak_path")")
    fi
    if python3 "${py_args[@]}" >/dev/null 2>&1 && [[ -f "$abs_out" ]]; then
      print -r -- "Rendered icon (${size}x${size}): $abs_out"
      return 0
    fi
  fi

  if [[ -f "$APP_RESOURCES/AppIcon.icns" ]]; then
    sips -s format png -z "$size" "$size" "$APP_RESOURCES/AppIcon.icns" --out "$abs_out" >/dev/null
    print -r -- "Rendered icon (${size}x${size}) from AppIcon.icns: $abs_out"
    return 0
  fi

  print -u2 "Error: unable to locate icon_1024.png, AppIcon.icns, or build_appicon.py"
  exit 1
}

resolve_resource_dir() {
  local d
  for d in "$APP_RESOURCES" "$PROJECT_ROOT/assets_orig" "$PROJECT_ROOT/assets/orig"; do
    if [[ -n "$d" && -f "$d/main.pak" && -d "$d/properties" ]]; then
      print -r -- "$d"
      return 0
    fi
  done
  return 1
}

build_resdir_args() {
  local arg
  for arg in "$@"; do
    if [[ "$arg" == "-resdir" ]]; then
      return 0
    fi
  done
  local resdir
  if resdir="$(resolve_resource_dir)"; then
    print -r -- "-resdir"
    print -r -- "$resdir"
  fi
}

run_headless_binary() {
  local bin
  bin="$(resolve_app_binary)" || {
    print -u2 "Error: Plants vs. Zombies app binary not found at $APP_BUNDLE"
    exit 2
  }
  local extra_args=()
  local line
  for line in "${(@f)$(build_resdir_args "$@")}"; do
    [[ -n "$line" ]] && extra_args+=("$line")
  done
  PVZ_HEADLESS=1 \
  PVZ_MUTE=1 \
  SDL_HINT_MAC_BACKGROUND_APP=1 \
  SDL_AUDIODRIVER="${SDL_AUDIODRIVER:-dummy}" \
  exec "$bin" "${extra_args[@]}" "$@"
}

run_gui_binary() {
  local bin
  bin="$(resolve_app_binary)" || {
    print -u2 "Error: Plants vs. Zombies app binary not found at $APP_BUNDLE"
    exit 2
  }
  local extra_args=()
  local line
  for line in "${(@f)$(build_resdir_args "$@")}"; do
    [[ -n "$line" ]] && extra_args+=("$line")
  done
  exec "$bin" "${extra_args[@]}" "$@"
}

main() {
  if [[ $# -eq 0 ]]; then
    run_gui_binary
  fi

  local subcmd="$1"
  case "$subcmd" in
    --help|-h|help)
      print_help
      exit 0
      ;;
    --version|-v|version)
      local plist="$APP_BUNDLE/Contents/Info.plist"
      if [[ -f "$plist" ]]; then
        local ver
        ver="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "$plist" 2>/dev/null || echo '1.0.0')"
        print -r -- "Plants vs. Zombies (2009 / GOTY 1:1) macOS arm64 v${ver}"
      else
        print -r -- "Plants vs. Zombies (2009 / GOTY 1:1) macOS arm64"
      fi
      exit 0
      ;;
    render-icon)
      shift
      cmd_render_icon "$@"
      exit 0
      ;;
    --render-icon)
      shift
      if [[ $# -ge 1 && "$1" != -* ]]; then
        local out_arg="$1"
        local size_arg="${2:-1024}"
        cmd_render_icon --out "$out_arg" --size "$size_arg"
      else
        cmd_render_icon "$@"
      fi
      exit 0
      ;;
    --self-test|self-test)
      shift
      run_headless_binary --self-test "$@"
      ;;
    snapshot)
      shift
      local scene=""
      local out_path=""
      local scale="2"
      local passthrough=()
      while [[ $# -gt 0 ]]; do
        case "$1" in
          --scene|-s)
            [[ $# -ge 2 ]] || { print -u2 "Error: --scene requires a value"; exit 2; }
            scene="$2"
            shift 2
            ;;
          --out|-o)
            [[ $# -ge 2 ]] || { print -u2 "Error: --out requires a file path"; exit 2; }
            out_path="$2"
            shift 2
            ;;
          --scale)
            [[ $# -ge 2 ]] || { print -u2 "Error: --scale requires an integer"; exit 2; }
            scale="$2"
            shift 2
            ;;
          *)
            passthrough+=("$1")
            shift
            ;;
        esac
      done
      if [[ -z "$scene" || -z "$out_path" ]]; then
        print -u2 "Error: snapshot requires --scene <name> --out <path.png> [--scale <N>]"
        exit 2
      fi
      local abs_out
      abs_out="$(resolve_abs_path "$out_path")"
      mkdir -p "$(dirname "$abs_out")"
      run_headless_binary --snapshot "$scene" "$abs_out" "$scale" "${passthrough[@]}"
      ;;
    verify-cheats|--verify-cheats)
      shift
      run_headless_binary --verify-cheats "$@"
      ;;
    list-stages|--list-stages)
      shift
      run_headless_binary --list-stages "$@"
      ;;
    snapshot-panel|--snapshot-panel)
      shift
      local out_path=""
      local passthrough=()
      while [[ $# -gt 0 ]]; do
        case "$1" in
          --out|-o)
            [[ $# -ge 2 ]] || { print -u2 "Error: --out requires a path"; exit 2; }
            out_path="$(resolve_abs_path "$2")"
            shift 2
            ;;
          *)
            passthrough+=("$1")
            shift
            ;;
        esac
      done
      [[ -n "$out_path" ]] || { print -u2 "Error: snapshot-panel requires --out <path_or_dir>"; exit 2; }
      run_headless_binary --snapshot-panel --out "$out_path" "${passthrough[@]}"
      ;;
    verify-modes)
      shift
      run_headless_binary --verify-modes "$@"
      ;;
    simulate)
      shift
      run_headless_binary --simulate "$@"
      ;;
    audio-check)
      shift
      run_headless_binary --audio-check "$@"
      ;;
    bench)
      shift
      run_headless_binary --bench "$@"
      ;;
    adventure|minigames|puzzle|survival|endless|zengarden|almanac|shop)
      shift
      run_gui_binary --mode "$subcmd" "$@"
      ;;
    --snapshot|--verify-modes|--simulate|--audio-check|--bench)
      run_headless_binary "$@"
      ;;
    *)
      local a
      for a in "$@"; do
        case "$a" in
          --self-test|--snapshot|--snapshot-panel|--verify-cheats|--verify-modes|--list-stages|--simulate|--audio-check|--bench)
            run_headless_binary "$@"
            ;;
        esac
      done
      run_gui_binary "$@"
      ;;
  esac
}

main "$@"
