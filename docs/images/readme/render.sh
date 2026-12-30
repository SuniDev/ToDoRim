#!/bin/bash
# source.html의 각 영역을 2배 해상도 PNG로 만듭니다. Google Chrome이 필요합니다.
cd "$(dirname "$0")" || exit 1
chrome="/Applications/Google Chrome.app/Contents/MacOS/Google Chrome"
render() { # 이름, 가로, 세로
    local profile
    profile=$(mktemp -d)
    "$chrome" --headless --disable-gpu --hide-scrollbars --allow-file-access-from-files \
        --user-data-dir="$profile" --force-device-scale-factor=2 --default-background-color=00000000 \
        --virtual-time-budget=8000 --window-size="$2,$3" --screenshot="$PWD/$1.png" \
        "file://$PWD/source.html#$1" 2>/dev/null
    rm -rf "$profile"
}
render hero 880 440 &
render stats 880 172 &
render feature-group 520 560 &
render feature-color 520 560 &
wait
render feature-time 520 560 &
render feature-location 520 560 &
render upgrade 880 512 &
render architecture 880 284 &
render history 880 478 &
wait
