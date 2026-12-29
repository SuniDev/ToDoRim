#!/bin/bash
# 2019년 Realm 파일(포맷 5~9) 변환기를 정적 xcframework로 만든다.
#
#   사용법: build-legacy-realm.sh <realm-core v13.27.0 소스 폴더> <결과를 둘 폴더>
#
# 소스: https://github.com/realm/realm-core (tag v13.27.0) - 포맷 9를 읽을 수 있는 마지막 계열.
# 앱에는 현재 버전의 Realm도 들어 있으므로, 함수 하나만 남기고 모든 심볼을 숨겨 충돌을 막는다.
set -euo pipefail

CORE=$(cd "$1" && pwd)
OUT=$2
HERE=$(cd "$(dirname "$0")" && pwd)
MIN_IOS=16.0
WORK=$(mktemp -d)
trap 'rm -rf "$WORK"' EXIT

DEFINES=(-DNDEBUG -DREALM_NO_CONFIG -DREALM_INSTALL_LIBEXECDIR= -DREALM_ENABLE_ASSERTIONS=1
  -DREALM_ENABLE_ENCRYPTION=0 -DREALM_ENABLE_SYNC=0 -DREALM_ENABLE_GEOSPATIAL=0
  -DREALM_VERSION_MAJOR=13 -DREALM_VERSION_MINOR=27 -DREALM_VERSION_PATCH=0
  '-DREALM_VERSION_EXTRA=""' '-DREALM_VERSION_STRING="13.27.0"')

# Package.swift가 RealmCore/Bid 타깃에 넣는 파일 중 저장소(storage)에 필요한 것만 고른다.
# 위치 검색(geospatial)은 쓰지 않으므로 뺀다.
{ ls "$CORE"/src/realm/*.cpp "$CORE"/src/realm/impl/*.cpp "$CORE"/src/realm/util/*.cpp | grep -v '/geospatial.cpp$'
  echo "$HERE/LegacyRealmUpgrade.cpp"; } > "$WORK/cpp.txt"
BID="$CORE/src/external/IntelRDFPMathLib20U2/LIBRARY/src"
sed -n '/^let bidExcludes/,/^]/p' "$CORE/Package.swift" | grep -oE '"[^"]+\.c"' | tr -d '"' | sort > "$WORK/bid-excluded.txt"
(cd "$BID" && ls *.c | sort | comm -23 - "$WORK/bid-excluded.txt" | sed "s|^|$BID/|") > "$WORK/c.txt"

build_slice() { # <이름> <sdk> <target triple>
  local dir="$WORK/$1" sdk; sdk=$(xcrun --sdk "$2" --show-sdk-path); mkdir -p "$dir"
  local common=(-target "$3" -isysroot "$sdk" -Os -g0 -fvisibility=hidden -w "-ffile-prefix-map=$CORE=realm-core" "-ffile-prefix-map=$HERE=." "${DEFINES[@]}")
  export DIR="$dir"
  xargs -P 8 -I{} sh -c 'src=$1; shift; "$@" -c "$src" -o "$DIR/$(basename "$src").o"' _ {} \
    xcrun clang++ -std=c++17 -fvisibility-inlines-hidden "${common[@]}" -I"$CORE/src" -I"$CORE/src/external" -I"$HERE" < "$WORK/cpp.txt"
  xargs -P 8 -I{} sh -c 'src=$1; shift; "$@" -c "$src" -o "$DIR/$(basename "$src").o"' _ {} \
    xcrun clang "${common[@]}" -I"$BID" < "$WORK/c.txt"
  echo "_legacy_realm_upgrade" > "$dir/exports.txt"
  xcrun clang++ -target "$3" -isysroot "$sdk" -nostdlib -r -Wl,-exported_symbols_list,"$dir/exports.txt" "$dir"/*.o -o "$dir/LegacyRealmUpgrade.o"
  rm -f "$dir/libLegacyRealmUpgrade.a"; xcrun libtool -static -o "$dir/libLegacyRealmUpgrade.a" "$dir/LegacyRealmUpgrade.o"
}

build_slice ios-arm64 iphoneos "arm64-apple-ios$MIN_IOS"
build_slice sim-arm64 iphonesimulator "arm64-apple-ios$MIN_IOS-simulator"
build_slice sim-x86_64 iphonesimulator "x86_64-apple-ios$MIN_IOS-simulator"
mkdir -p "$WORK/sim"; lipo -create "$WORK/sim-arm64/libLegacyRealmUpgrade.a" "$WORK/sim-x86_64/libLegacyRealmUpgrade.a" -output "$WORK/sim/libLegacyRealmUpgrade.a"

mkdir -p "$WORK/include"; cp "$HERE/LegacyRealmUpgrade.h" "$WORK/include/"
printf 'module LegacyRealmUpgrade {\n    header "LegacyRealmUpgrade.h"\n    link "c++"\n    link "z"\n    link "compression"\n    link framework "CoreFoundation"\n    export *\n}\n' > "$WORK/include/module.modulemap"
rm -rf "$OUT/LegacyRealmUpgrade.xcframework"
xcodebuild -create-xcframework \
  -library "$WORK/ios-arm64/libLegacyRealmUpgrade.a" -headers "$WORK/include" \
  -library "$WORK/sim/libLegacyRealmUpgrade.a" -headers "$WORK/include" \
  -output "$OUT/LegacyRealmUpgrade.xcframework"
