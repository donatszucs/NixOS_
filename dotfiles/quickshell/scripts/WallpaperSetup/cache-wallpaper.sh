#!/usr/bin/env bash
set -euo pipefail

CACHE_ROOT="${XDG_CACHE_HOME:-$HOME/.cache}/quickshell/wallpapers"
THUMB_DIR="$CACHE_ROOT/thumbs"
SCALED_DIR="$CACHE_ROOT/scaled"

cmd="${1:-}"
shift || true

case "$cmd" in
    thumbs-all)
        dir="${1:?missing directory}"
        mkdir -p "$THUMB_DIR"
        shopt -s nullglob nocaseglob
        files=("$dir"/*.png "$dir"/*.jpg "$dir"/*.jpeg "$dir"/*.webp)
        shopt -u nocaseglob

        declare -A valid_thumbs=()
        pids=()
        for src in "${files[@]}"; do
            [ -f "$src" ] || continue
            base="$(basename "$src")"
            thumb="$THUMB_DIR/${base}.jpg"
            valid_thumbs["${base}.jpg"]=1
            if [ ! -f "$thumb" ] || [ "$src" -nt "$thumb" ]; then
                (
                    tmp="${thumb}.tmp.${BASHPID}.jpg"
                    if ffmpeg -nostdin -y -v error -i "$src" \
                        -vf "scale=896:448:force_original_aspect_ratio=increase,crop=896:448" \
                        -frames:v 1 -q:v 4 "$tmp"; then
                        mv -f "$tmp" "$thumb"
                    else
                        rm -f "$tmp"
                    fi
                ) &
                pids+=($!)
                if [ "${#pids[@]}" -ge 4 ]; then
                    wait "${pids[0]}" || true
                    pids=("${pids[@]:1}")
                fi
            fi
        done
        for pid in "${pids[@]}"; do
            wait "$pid" || true
        done

        for existing in "$THUMB_DIR"/*.jpg; do
            [ -e "$existing" ] || continue
            ebase="$(basename "$existing")"
            if [ -z "${valid_thumbs[$ebase]:-}" ]; then
                rm -f "$existing"
            fi
        done

        if [ "${#files[@]}" -gt 0 ]; then
            while IFS= read -r -d '' src; do
                base="$(basename "$src")"
                thumb="$THUMB_DIR/${base}.jpg"
                if [ -f "$thumb" ]; then
                    printf '%s\t%s\t%s\n' "$base" "$src" "$thumb"
                fi
            done < <(
                for src in "${files[@]}"; do
                    [ -f "$src" ] && printf '%s\t%s\0' "$(basename "$src")" "$src"
                done | LC_ALL=C sort -z -t $'\t' -k1,1 | cut -z -f2-
            )
        fi
        ;;
    scale-for-monitor)
        src="${1:?missing source}"
        mon="${2:?missing monitor}"
        width="${3:?missing width}"
        height="${4:?missing height}"
        mkdir -p "$SCALED_DIR"
        out="$SCALED_DIR/${mon}.jpg"
        meta="$SCALED_DIR/.${mon}.meta"
        src_real="$(readlink -f "$src")"
        src_mtime="$(stat -c '%Y' "$src_real" 2>/dev/null || echo 0)"
        key="${src_real}|${src_mtime}|${width}x${height}"
        # Stamp prevents skipping re-encode when switching to an older source file.
        if [ ! -f "$out" ] || [ ! -f "$meta" ] || [ "$(cat "$meta" 2>/dev/null || true)" != "$key" ]; then
            tmp="${out}.tmp.$$.jpg"
            if ffmpeg -nostdin -y -v error -i "$src_real" \
                -vf "scale=${width}:${height}:force_original_aspect_ratio=increase,crop=${width}:${height}" \
                -frames:v 1 -q:v 2 "$tmp"; then
                mv -f "$tmp" "$out"
                printf '%s\n' "$key" > "$meta"
            else
                rm -f "$tmp"
                exit 1
            fi
        fi
        printf '%s\n' "$out"
        ;;
    *)
        echo "Usage: $0 {thumbs-all <dir>|scale-for-monitor <src> <monitor> <width> <height>}" >&2
        exit 1
        ;;
esac
