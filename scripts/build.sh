#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT_DIR"

DIST_DIR="$ROOT_DIR/dist"
mkdir -p "$DIST_DIR"

SOURCES=(
    src/Core/SGDiagnostics.m
    src/Core/SGTOTPGenerator.m
    src/Core/SGTokenModel.m
    src/Core/SGTokenParser.m
    src/Core/SGKeychainStore.m
    src/Core/SGAuthContextReader.m
    src/UI/SGTheme.m
    src/UI/SGAccountCell.m
    src/UI/SGImportViewController.m
    src/UI/SGManagerViewController.m
    src/Hook/SGEntryInjector.m
)

build_dylib_xcode() {
    echo "=== Building standalone arm64 dylib with Xcode (no Theos required) ==="
    local sdk
    sdk="$(xcrun --sdk iphoneos --show-sdk-path)"
    xcrun --sdk iphoneos clang \
        -arch arm64 \
        -isysroot "$sdk" \
        -miphoneos-version-min=15.0 \
        -dynamiclib \
        -fobjc-arc \
        -O2 \
        -Isrc \
        -Wall -Wextra -Wno-unused-parameter \
        -install_name "@rpath/SteamGuardHelper.dylib" \
        -framework UIKit \
        -framework Foundation \
        -framework Security \
        -framework QuartzCore \
        -framework UniformTypeIdentifiers \
        "${SOURCES[@]}" \
        -o "$DIST_DIR/SteamGuardHelper.dylib"
    if command -v codesign >/dev/null 2>&1; then
        codesign -f -s - "$DIST_DIR/SteamGuardHelper.dylib" >/dev/null 2>&1 || true
    fi
    echo "Output dylib: $DIST_DIR/SteamGuardHelper.dylib"
}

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

run_unit_tests() {
    echo "=== Running core unit tests (macOS) ==="
    local bin="/tmp/sghelper_test_core"
    clang -fobjc-arc -Isrc -Wall -Wextra -Wno-unused-parameter \
        -framework Foundation \
        src/Core/SGTOTPGenerator.m \
        src/Core/SGTokenModel.m \
        src/Core/SGTokenParser.m \
        tests/test_core.m \
        -o "$bin"
    "$bin"
    rm -f "$bin"
}

TARGET_SCHEME="${1:-all}"

case "$TARGET_SCHEME" in
    test)
        run_unit_tests
        exit 0
        ;;
    dylib)
        build_dylib_xcode
        ;;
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
        echo "Usage: $0 [all|dylib|roothide|rootless|test]"
        exit 1
        ;;
esac

echo "=== Done. Artifacts in $DIST_DIR ==="
ls -lh "$DIST_DIR"
