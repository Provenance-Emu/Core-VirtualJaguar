#!/bin/bash
# Build the static Virtual Jaguar engine (libjaguar + libretro-common + libchdr) XCFramework for
# iOS, tvOS, visionOS, macOS and Catalyst, from the same SwiftPM targets the app compiles in source mode.
#
#   Scripts/build_engine.sh [output directory]   (default build/engine)
#
# Writes VirtualJaguarEngine.xcframework, VirtualJaguarEngine.xcframework.zip and prints the
# SwiftPM checksum of the zip. Needs Xcode; run it from a checkout with the submodule present.
set -euo pipefail
root=$(cd "$(dirname "$0")/.." && pwd)
name=VirtualJaguarEngine
out=${1:-"$root/build/engine"}
mkdir -p "$out"
out=$(cd "$out" && pwd)
stage=$(mktemp -d "$out/stage.XXXXXX")
trap 'rm -rf "$stage"' EXIT

[[ -f "$root/Sources/virtualjaguar-libretro/libretro.c" ]] ||
    { echo "Sources/virtualjaguar-libretro is empty: git submodule update --init" >&2; exit 1; }

# A consumer that calls into the archive: every slice must link it without missing symbols.
cat > "$stage/smoke.c" <<'EOF'
unsigned retro_api_version(void);
void retro_init(void);
void retro_deinit(void);
int main(void) {
    retro_init();
    retro_deinit();
    return retro_api_version() == 1 ? 0 : 1;
}
EOF

export PV_VIRTUALJAGUAR_BUILD_ENGINE=1
args=()
for platform in iphoneos iphonesimulator appletvos appletvsimulator macosx maccatalyst xros xrsimulator; do
    sdk_name=$platform
    case "$platform" in
        iphoneos) triple=arm64-apple-ios17.0 ;;
        iphonesimulator) triple=arm64-apple-ios17.0-simulator ;;
        appletvos) triple=arm64-apple-tvos17.0 ;;
        appletvsimulator) triple=arm64-apple-tvos17.0-simulator ;;
        macosx) triple=arm64-apple-macosx14.0 ;;
        maccatalyst) triple=arm64-apple-ios17.0-macabi; sdk_name=macosx ;;
        xros) triple=arm64-apple-xros1.0 ;;
        xrsimulator) triple=arm64-apple-xros1.0-simulator ;;
    esac
    sdk=$(xcrun --sdk "$sdk_name" --show-sdk-path)
    opts=(--build-system native --package-path "$root" --product "$name" --configuration release
          --scratch-path "$out/$platform" --triple "$triple" --sdk "$sdk")
    echo "::group::$triple"
    xcrun swift build "${opts[@]}" -j "${JOBS:-4}"
    bin=$(xcrun swift build "${opts[@]}" --show-bin-path)
    mkdir "$stage/$platform"
    xcrun strip -S -o "$stage/$platform/lib$name.a" "$bin/lib$name.a"
    [[ "$(xcrun lipo -archs "$stage/$platform/lib$name.a")" == arm64 ]] ||
        { echo "$platform: expected an arm64-only archive" >&2; exit 1; }
    xcrun --sdk "$sdk_name" clang -target "$triple" -isysroot "$sdk" "$stage/smoke.c" \
        "$stage/$platform/lib$name.a" -o "$stage/$platform/smoke"
    echo "Linked a consumer for $triple"
    echo "::endgroup::"
    args+=(-library "$stage/$platform/lib$name.a")
done
xcodebuild -create-xcframework "${args[@]}" -output "$stage/$name.xcframework"
cp "$root/Sources/virtualjaguar-libretro/LICENSE" "$stage/$name.xcframework/LICENSE.txt"
python3 - "$stage/$name.xcframework/Info.plist" <<'PYTHON'
import plistlib, sys
with open(sys.argv[1], "rb") as info:
    libraries = plistlib.load(info)["AvailableLibraries"]
expected = {(os, variant) for os in ("ios", "tvos", "xros") for variant in ("", "simulator")}
expected.update({("macos", ""), ("ios", "maccatalyst")})
actual = {(lib["SupportedPlatform"], lib.get("SupportedPlatformVariant", ""))
          for lib in libraries if "arm64" in lib["SupportedArchitectures"]}
if actual != expected:
    sys.exit(f"Unexpected arm64 platform matrix: {actual ^ expected}")
PYTHON
rm -rf "$out/$name.xcframework" "$out/$name.xcframework.zip"
cp -R "$stage/$name.xcframework" "$out/"
ditto -c -k --keepParent "$stage/$name.xcframework" "$out/$name.xcframework.zip"
swift package compute-checksum "$out/$name.xcframework.zip"
