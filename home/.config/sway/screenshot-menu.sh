#!/bin/bash
# Screenshot, then pick what to do with it from a menu.
#   screenshot-menu.sh          drag to select a region (Esc/right-click cancels)
#   screenshot-menu.sh all      all screens, no selection
#
# Menu: Copy | Copy + Save | Save | Edit (draw in swappy, press Esc, then pick from the menu again)
# Saved shots go to ~/Pictures/Screenshots.

export PATH="$HOME/.local/bin:$PATH"

SAVE_DIR="$HOME/Pictures/Screenshots"
mkdir -p "$SAVE_DIR"
FILE="$SAVE_DIR/screenshot_$(date +%Y-%m-%d_%H-%M-%S).png"
TMP=$(mktemp --suffix=.png)
trap 'rm -f "$TMP"' EXIT

notify() { notify-send -a Screenshot -i "$2" "$1" "$3"; }

if [ "$1" = all ]; then
    grim "$TMP"
else
    GEOM=$(slurp -d) || exit 0   # cancelled
    [ -n "$GEOM" ] || exit 0
    grim -g "$GEOM" "$TMP"
fi

[ -s "$TMP" ] || { notify-send -a Screenshot "Screenshot failed" "grim produced no image"; exit 1; }

# Menu loops so "Edit" comes back here with the edited image.
while :; do
    CHOICE=$(printf '%s\n' "󰆏  Copy" "󰆓  Copy + Save" "󰉉  Save" "󰏫  Edit" \
        | ~/.local/bin/launcher -d -p "󰹑   " --lines 4 -w 22)

    case "$CHOICE" in
        *"Copy + Save")
            cp "$TMP" "$FILE"
            wl-copy --type image/png < "$TMP"
            notify "Screenshot copied & saved" "$FILE" "~/Pictures/Screenshots/$(basename "$FILE")" ;;
        *Copy)
            wl-copy --type image/png < "$TMP"
            LAST="${XDG_CACHE_HOME:-$HOME/.cache}/screenshot-last.png"   # $TMP is deleted on exit
            cp "$TMP" "$LAST"
            notify "Screenshot copied" "$LAST" "Not saved to disk." ;;
        *Save)
            cp "$TMP" "$FILE"
            notify "Screenshot saved" "$FILE" "~/Pictures/Screenshots/$(basename "$FILE")" ;;
        *Edit)
            # Draw, then close swappy (Esc); -o writes the edited image on exit
            EDITED=$(mktemp --suffix=.png)
            swappy -f "$TMP" -o "$EDITED"
            [ -s "$EDITED" ] && mv "$EDITED" "$TMP" || rm -f "$EDITED"
            continue ;;
    esac
    exit 0   # done, or menu dismissed
done
