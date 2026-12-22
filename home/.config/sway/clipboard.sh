#!/bin/bash
# Clipboard history picker (cliphist + launcher), with previews for images:
# a small one in the list and a large one of the selected entry beside it.
#   clipboard.sh           open the picker
#   clipboard.sh thumbs    only make missing previews
# cliphist lines are "<id>\t<preview>"; only the preview is shown, and the
# picked line is found again by its index.

THUMBS="${XDG_CACHE_HOME:-$HOME/.cache}/cliphist-thumbs"
mkdir -p "$THUMBS"

LIST=$(cliphist list)
[ -z "$LIST" ] && { ~/.config/sway/osd.sh "󰅌" "Clipboard empty"; exit 0; }

# Image entries look like "[[ binary data 166 KiB png 1423x836 ]]"
IMAGE='^([0-9]+)	\[\[ binary data (.+) (png|jpe?g|gif|bmp|webp|tiff) ([0-9]+x[0-9]+) \]\]$'

# Make a preview for every image that doesn't have one yet, all in one go
make_thumbs() {
    grep -E "$IMAGE" <<<"$LIST" | python3 -c '
import os, subprocess, sys
from concurrent.futures import ThreadPoolExecutor
import gi
gi.require_version("GdkPixbuf", "2.0")
from gi.repository import GdkPixbuf
SIZE = 512
def make(line):
    out = os.path.join(sys.argv[1], line.split("\t")[0] + ".png")
    if os.path.exists(out):
        return
    try:
        data = subprocess.run(["cliphist", "decode"], input=line.encode(), capture_output=True).stdout
        loader = GdkPixbuf.PixbufLoader()
        loader.write(data); loader.close()
        p = loader.get_pixbuf()
        s = min(1, SIZE / max(p.get_width(), p.get_height()))
        p = p.scale_simple(max(1, int(p.get_width() * s)), max(1, int(p.get_height() * s)), GdkPixbuf.InterpType.BILINEAR)
        # Write then rename, so a half-written preview is never shown
        p.savev(out + ".tmp", "png", [], []); os.rename(out + ".tmp", out)
    except Exception as e:
        print(f"no preview for {line!r}: {e}", file=sys.stderr)
with ThreadPoolExecutor(4) as pool:
    list(pool.map(make, sys.stdin.read().splitlines()))
' "$THUMBS"
}

entries() {
    local line
    while IFS= read -r line; do
        if [[ $line =~ $IMAGE ]]; then
            printf 'Image  %s  %s\0icon\x1f%s\n' "${BASH_REMATCH[4]}" "${BASH_REMATCH[2]}" "$THUMBS/${BASH_REMATCH[1]}.png"
        else
            printf '%s\n' "${line#*$'\t'}"
        fi
    done <<<"$LIST"
}

make_thumbs
[ "$1" = thumbs ] && exit 0

IDX=$(entries | ~/.local/bin/launcher -d --index --preview --button "󰩹  Clear all" -p "󰅌   " -w 60 -l 8)
case $? in
    0)  ;;
    10) # Clear all: can't be undone, so ask first
        COUNT=$(wc -l <<<"$LIST")
        ANSWER=$(printf '%s\n' "󰜺  Keep it" "󰩹  Delete all $COUNT items" | ~/.local/bin/launcher -d -p "󰩹   " -l 2 -w 30)
        if [[ $ANSWER == *Delete* ]]; then
            cliphist wipe
            wl-copy --clear
            rm -f "$THUMBS"/*.png
            ~/.config/sway/osd.sh "󰩹" "Clipboard cleared"
        fi
        exit 0 ;;
    *)  exit 0 ;;
esac

LINE=$(sed -n "$((IDX + 1))p" <<<"$LIST")
cliphist decode <<<"$LINE" | wl-copy

# Picked an image: show it in a notification as a preview
ID=${LINE%%$'\t'*}
[ -f "$THUMBS/$ID.png" ] && notify-send -a Screenshot -i "$THUMBS/$ID.png" "Image copied" "$(grep -oE '[0-9]+x[0-9]+' <<<"$LINE" | tail -1)"

# Drop previews of entries that left the history
for t in "$THUMBS"/*.png; do
    [ -e "$t" ] || continue
    id=$(basename "$t" .png)
    grep -q "^$id"$'\t' <<<"$LIST" || rm -f "$t"
done
