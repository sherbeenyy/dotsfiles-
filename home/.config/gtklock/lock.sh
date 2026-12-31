#!/bin/bash
# Lock the screen with the chosen style (styles/*.css), in the active theme's colors.
#   lock.sh           lock; returns once the screen is locked
#   lock.sh pick      choose a style from a menu
#   lock.sh <style>   lock with that style this once
# Falls back to swaylock if gtklock is missing or can't lock.
#
# A style is a CSS file with settings in its first comment, one per "lock:" line:
#   about, background (blur, sharp, none), time and date (see date(1), \n for a new line),
#   halign, valign and text (start, center, end), datefirst, spread (password at the
#   far end; needs valign=fill), width (of the password box)
# A style can also have its own layout: styles/<style>.sh, which prints it (see terminal.sh).
# The password box appears on a key press or mouse move and hides again after 10 seconds.

DIR="$HOME/.config/gtklock"
CACHE="$HOME/.cache/gtklock"
CHOSEN="$DIR/style"
THEME="$HOME/.config/themes/current"
WALL="$HOME/.local/share/backgrounds/back.jpg"
[ -e "$THEME/wallpaper.png" ] && WALL=$(readlink -f "$THEME/wallpaper.png")
FONT=
[ -e "$THEME/settings" ] && . "$THEME/settings"
GTKLOCK="${GTKLOCK:-gtklock}"

setting() {  # setting <style> <name> <default>
    local v; v=$(sed -n "s/^.*lock: $2=//p" "$DIR/styles/$1.css" | head -1 | sed 's# *\*/ *$##')
    printf '%s' "${v:-$3}"
}

STYLE=$(cat "$CHOSEN" 2>/dev/null)
[ -e "$DIR/styles/$STYLE.css" ] || STYLE=minimal

if [ "$1" = pick ]; then
    names=() rows=()
    for f in "$DIR"/styles/*.css; do
        n=$(basename "$f" .css)
        names+=("$n")
        row="${n^}  ·  $(setting "$n" about)"
        [ "$n" = "$STYLE" ] && row="$row (Active)"
        rows+=("$row")
    done
    i=$(for k in "${!names[@]}"; do
            printf '%s\0icon\x1f%s\n' "${rows[$k]}" "$DIR/previews/${names[$k]}.jpg"
        done | ~/.local/bin/launcher -d --index --preview -p "󰌾   " -l "${#names[@]}")
    [[ $i =~ ^[0-9]+$ ]] || exit 0
    echo "${names[$i]}" > "$CHOSEN"
    notify-send -a "Lock screen" "Lock screen: ${names[$i]^}" "Super+Escape to lock"
    exit 0
fi

if [ -n "$1" ]; then
    [ -e "$DIR/styles/$1.css" ] || { echo "No such style: $1" >&2; exit 1; }
    STYLE=$1
fi

# Already locked: nothing to do
pgrep -u "$UID" -x "gtklock|swaylock" >/dev/null && [ -z "$LOCK_TEST" ] && exit 0
# Passwords are typed in English, and gtklock doesn't show the layout
swaymsg -q input type:keyboard xkb_switch_layout 0
command -v "$GTKLOCK" >/dev/null || exec swaylock -f

# The styles are made for 1920x1080: shrink them to fit the smallest screen
SCALE=$(swaymsg -r -t get_outputs | jq -r '[.[] | select(.active) | .rect | .width / 1920, .height / 1080] | min // 1 | [., 1] | min')
[[ $SCALE =~ ^[0-9.]+$ ]] || SCALE=1

mkdir -p "$CACHE"
image=
case "$(setting "$STYLE" background blur)" in
    blur)  image="$HOME/.cache/lock-background.jpg" ;;  # made by switch-theme.sh
    sharp) image="$CACHE/wallpaper.jpg"
           # A screen-sized copy, so locking doesn't wait for a huge wallpaper to load
           if [ ! -e "$image" ] || [ "$(cat "$image.source" 2>/dev/null)" != "$WALL" ] || [ "$(readlink -f "$WALL")" -nt "$image" ]; then
               echo "$WALL" > "$image.source"
               timeout 5 ffmpeg -loglevel error -y -i "$WALL" -vf "scale=2560:-2" -frames:v 1 -update 1 -q:v 2 "$image" </dev/null
           fi ;;
esac

{
    cat "$HOME/.config/themes/current/waybar-colors.css" "$DIR/base.css"
    [ -e "$image" ] && echo "window { background-image: url(\"$image\"); }"
    [ -n "$FONT" ] && echo "window { font-family: \"$FONT\", \"Iosevka Nerd Font Propo\"; }"
    cat "$DIR/styles/$STYLE.css"
} | perl -pe 's/(\d+)px/($1 > 4 ? int($1 * '"$SCALE"' + 0.5) : $1) . "px"/ge' > "$CACHE/$STYLE.css"

# gtklock locks even with a broken layout, and then there's no password box to unlock with.
# So only use a style's own layout if it's valid and has the box.
valid() {
    timeout 3 python3 -I - "$1" <<'PY' 2>/dev/null
import sys, xml.etree.ElementTree as ET
objects = {o.get("id"): o for o in ET.parse(sys.argv[1]).iter("object")}
need = "window-box info-box time-box clock-label date-label body-revealer body-grid input-label input-field " \
       "message-revealer message-scrolled-window message-box error-label warning-label unlock-button"
ok = all(i in objects for i in need.split()) and any(
    s.get("handler") == "window_pw_check" for s in objects["input-field"].iter("signal"))
sys.exit(not ok)
PY
}
if ! { [ -x "$DIR/styles/$STYLE.sh" ] && timeout 3 "$DIR/styles/$STYLE.sh" > "$CACHE/$STYLE.ui" \
       && valid "$CACHE/$STYLE.ui"; }; then
    text=$(setting "$STYLE" text center)
    case "$text" in start) xalign=0 ;; end) xalign=1 ;; *) xalign=0.5 ;; esac
    clockpos=0 datepos=1
    [ "$(setting "$STYLE" datefirst no)" = yes ] && clockpos=1 datepos=0
    sed -e "s/@halign@/$(setting "$STYLE" halign center)/" \
        -e "s/@valign@/$(setting "$STYLE" valign center)/" \
        -e "s/@text@/$text/" -e "s/@xalign@/$xalign/" \
        -e "s/@clockpos@/$clockpos/" -e "s/@datepos@/$datepos/" \
        -e "s/@spread@/$(setting "$STYLE" spread no)/" \
        -e "s/@width@/$(setting "$STYLE" width 380)/" "$DIR/layout.ui" > "$CACHE/$STYLE.ui"
fi

"$GTKLOCK" -d -S -H -T 10 -s "$CACHE/$STYLE.css" -x "$CACHE/$STYLE.ui" \
    -t "$(printf '%b' "$(setting "$STYLE" time '%-I:%M')")" \
    -D "$(setting "$STYLE" date '%A, %d %B')" || exec swaylock -f
