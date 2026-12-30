#!/usr/bin/env bash

CONFIG_ONLY=0
if [ "${1:-}" = "--config-only" ]; then
    CONFIG_ONLY=1
fi

CONF_FILE="$HOME/nixos-config/dotfiles/hypr/hyprpaper.conf"
TEMPS_DIR="$HOME/nixos-config/dotfiles/hypr/temps"
DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
DEFAULT="$DIR/default.jpg"

mkdir -p "$TEMPS_DIR"

TMP_CONF="$(mktemp)"
trap 'rm -f "$TMP_CONF"' EXIT

while IFS=$'\t' read -r MON W H; do
    [ -n "$MON" ] || continue
    LINK="$TEMPS_DIR/wallpaper_$MON"

    # Create placeholder symlink when target is missing or dangling.
    if [ ! -e "$LINK" ]; then
        rm -f "$LINK"
        ln -s "$DEFAULT" "$LINK"
    fi

    ORIG="$(readlink -f "$LINK")"
    SCALED="$("$DIR/cache-wallpaper.sh" scale-for-monitor "$ORIG" "$MON" "$W" "$H")"
    if [ -z "$SCALED" ] || [ ! -f "$SCALED" ]; then
        SCALED="$LINK"
    fi

    {
        echo "wallpaper {"
        echo "    monitor = $MON"
        echo "    path = $SCALED"
        echo "    fit_mode = cover"
        echo "}"
        echo ""
    } >> "$TMP_CONF"
done < <(hyprctl monitors -j | jq -r 'sort_by(.name)[] | "\(.name)\t\(.width)\t\(.height)"')

{
    echo "wallpaper {"
    echo "    monitor = "
    echo "    path = $DEFAULT"
    echo "    fit_mode = cover"
    echo "}"
    echo ""
    echo "splash = false"
} >> "$TMP_CONF"

if ! cmp -s "$TMP_CONF" "$CONF_FILE" 2>/dev/null; then
    cp "$TMP_CONF" "$CONF_FILE"
fi
rm -f "$TMP_CONF"

if [ "$CONFIG_ONLY" -eq 0 ]; then
    exec hyprpaper
fi