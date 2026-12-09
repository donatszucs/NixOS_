#!/usr/bin/env bash

CONF_FILE="$HOME/nixos-config/dotfiles/hypr/hyprpaper.conf"
TEMPS_DIR="$HOME/nixos-config/dotfiles/hypr/temps"
DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
DEFAULT="$DIR/default.jpg"

mkdir -p "$TEMPS_DIR"

echo "" > "$CONF_FILE"

MONITORS=$(hyprctl monitors -j | jq -r '.[] | .name')

for MON in $MONITORS; do
    LINK="$TEMPS_DIR/wallpaper_$MON"
    
    # Create placeholder symlink when target is missing or dangling.
    if [ ! -e "$LINK" ]; then
        rm -f "$LINK"
        ln -s "$DEFAULT" "$LINK"
    fi

    {
        echo "wallpaper {"
        echo "    monitor = $MON"
        echo "    path = $LINK"
        echo "    fit_mode = cover"
        echo "}"
        echo ""
    } >> "$CONF_FILE"
done

{
    echo "wallpaper {"
    echo "    monitor = "
    echo "    path = $DEFAULT"
    echo "    fit_mode = cover"
    echo "}"
    echo ""
    echo "splash = false"
} >> "$CONF_FILE"

hyprpaper