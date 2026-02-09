#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT_DIR"

DIST_DIR="$ROOT_DIR/dist"
mkdir -p "$DIST_DIR"

build_scheme() {
    local scheme="$1"
    local theos_dir="$2"

    echo "=== Building [$scheme] with THEOS=$theos_dir ==="
    rm -rf "$ROOT_DIR/.theos" "$ROOT_DIR/packages"
    THEOS="$theos_dir" THEOS_PACKAGE_SCHEME="$scheme" make package FINALPACKAGE=1

    local deb
    deb="$(ls -t "$ROOT_DIR"/packages/*.deb | head -n 1)"
    cp -f "$deb" "$DIST_DIR/"
    echo "Output deb: $DIST_DIR/$(basename "$deb")"

    if [[ "$scheme" == "rootless" ]]; then
        local dylib="$ROOT_DIR/.theos/obj/SteamGuardHelper.dylib"
        if [[ -f "$dylib" ]]; then
            cp -f "$dylib" "$DIST_DIR/SteamGuardHelper.dylib"
            echo "Output dylib (for IPA sideload): $DIST_DIR/SteamGuardHelper.dylib"
        fi
    fi
}

TARGET_SCHEME="${1:-all}"

case "$TARGET_SCHEME" in
    roothide)
        build_scheme "roothide" "${THEOS_ROOTHIDE:-$HOME/theos-roothide}"
        ;;
    rootless)
        build_scheme "rootless" "${THEOS_ROOTLESS:-$HOME/theos}"
        ;;
    all)
        build_scheme "rootless" "${THEOS_ROOTLESS:-$HOME/theos}"
        build_scheme "roothide" "${THEOS_ROOTHIDE:-$HOME/theos-roothide}"
        ;;
    *)
        echo "Usage: $0 [all|roothide|rootless]"
        exit 1
        ;;
esac

echo "=== Done. Artifacts in $DIST_DIR ==="
ls -lh "$DIST_DIR"
