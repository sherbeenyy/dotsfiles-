#!/bin/bash

THEME=$1
if [ -z "$THEME" ]; then
  echo "Usage: ./switch-theme.sh <theme-name>"
  echo "Available themes: tokyo-night, gruvbox, catppuccin, nord, dracula"
  echo "                  one-dark, rose-pine, everforest, monokai-pro, kanagawa, pitch-black"
  exit 1
fi

THEME_DIR="$HOME/.config/themes/$THEME"

if [ ! -d "$THEME_DIR" ]; then
  echo "Error: Theme '$THEME' does not exist."
  exit 1
fi

# 1. Update the master symlink for includes
ln -sfn "$THEME_DIR" "$HOME/.config/themes/current"

# 2. Symlink Starship directly (since it doesn't support includes)
ln -sf "$THEME_DIR/starship.toml" "$HOME/.config/starship.toml"

# 3. Compile configs for apps that do not support "include" properly on this version
cat "$HOME/.config/fuzzel/fuzzel.ini.base" "$THEME_DIR/fuzzel-colors.ini" > "$HOME/.config/fuzzel/fuzzel.ini"
cat "$HOME/.config/mako/config.base" "$THEME_DIR/mako-colors" "$HOME/.config/mako/config.categories" > "$HOME/.config/mako/config"
# Shared look of the launcher and notifications, in the theme's colors
color() { grep -oP "@define-color $1 #\K[0-9a-fA-F]{6}" "$THEME_DIR/waybar-colors.css"; }
BG=$(color bg) FG=$(color fg) ACCENT=$(color accent) RED=$(color red)
# See-through with SwayFX (it blurs what's behind), nearly solid on stock sway
GLASS=f2
[ -x "$HOME/.local/opt/swayfx/bin/sway" ] && [ ! -e "$HOME/.config/sway/stock" ] && GLASS=99
# The launcher is darker, so its text stands out over any window
PANEL=f2
[ "$GLASS" = 99 ] && PANEL=cc

cat >> "$HOME/.config/fuzzel/fuzzel.ini" <<EOF

[colors]
background=$BG$PANEL
text=${FG}b3
prompt=${ACCENT}ff
placeholder=${FG}66
input=${FG}ff
match=${ACCENT}ff
selection=${ACCENT}00
selection-text=${ACCENT}ff
selection-match=${FG}ff
border=${ACCENT}ff
EOF

mkdir -p "$HOME/.config/rofi"
cat > "$HOME/.config/rofi/colors.rasi" <<EOF
* {
    bg: #$BG;
    fg: #$FG;
    accent: #$ACCENT;
    red: #$RED;
    glass: #$BG$PANEL;
    field: #${FG}12;
    soft: #${FG}cc;
    dim: #${FG}66;
}
EOF

# Notifications: the launcher's dark panel, title in the accent color, no app name
TITLE="<b><span color='#$ACCENT'>%s</span></b>"
cat >> "$HOME/.config/mako/config" <<EOF

[urgency=low]
background-color=#$BG$PANEL
border-color=#${FG}33
text-color=#${FG}b3
format=<b>%s</b>\\n%b

[urgency=normal]
background-color=#$BG$PANEL
border-color=#$ACCENT
text-color=#${FG}d9
format=$TITLE\\n%b

[urgency=critical]
background-color=#$BG$PANEL
border-color=#$RED
text-color=#${FG}
format=<b><span color='#$RED'>%s</span></b>\\n%b

[body=""]
format=<b>%s</b>

[category=osd]
format=%b
progress-color=over #${ACCENT}66
EOF

# GTK apps and icons: the Yaru accent closest to the theme
case "$THEME" in
    catppuccin|rose-pine|dracula) YARU=Yaru-purple ;;
    everforest)                   YARU=Yaru-sage ;;
    gruvbox|monokai-pro)          YARU=Yaru-bark ;;
    *)                            YARU=Yaru-blue ;;
esac
sed -i "s/^icon-theme=.*/icon-theme=$YARU/" "$HOME/.config/fuzzel/fuzzel.ini"
sed -i "s#^icon-path=.*#icon-path=/usr/share/icons/$YARU:/usr/share/icons/Yaru#" "$HOME/.config/mako/config"
# Same font as the terminal in every GTK app (and Chrome's own interface)
gsettings set org.gnome.desktop.interface font-name "Iosevka Nerd Font Propo 12" 2>/dev/null
gsettings set org.gnome.desktop.interface document-font-name "Iosevka Nerd Font Propo 12" 2>/dev/null
gsettings set org.gnome.desktop.interface monospace-font-name "Iosevka Nerd Font 12" 2>/dev/null
gsettings set org.gnome.desktop.interface gtk-theme "$YARU-dark" 2>/dev/null
echo "configuration { icon-theme: \"$YARU\"; }" >> "$HOME/.config/rofi/colors.rasi"
gsettings set org.gnome.desktop.interface icon-theme "$YARU" 2>/dev/null

# Lock screen: theme colors over a blurred copy of the wallpaper
LOCK=$(cat "$HOME/.config/swaylock/config.base")
for c in bg fg accent red yellow; do
    hex=$(grep -oP "@define-color $c \K#[0-9a-fA-F]{6}" "$THEME_DIR/waybar-colors.css")
    LOCK=${LOCK//@$c@/${hex#\#}}
done
rm -f "$HOME/.config/swaylock/config"
printf '%s\n' "$LOCK" > "$HOME/.config/swaylock/config"
WALL="$HOME/.local/share/backgrounds/back.jpg"
BLURRED="$HOME/.cache/lock-background.jpg"
if [ ! -e "$BLURRED" ] || [ "$(readlink -f "$WALL")" -nt "$BLURRED" ]; then
    ffmpeg -loglevel error -y -i "$WALL" -vf "scale=1920:-2,gblur=sigma=18" -frames:v 1 -update 1 -q:v 3 "$BLURRED"
fi

# 4. Reload daemons to apply changes live (skipped outside sway, e.g. during install)
[ -z "$SWAYSOCK" ] && exit 0
pkill -x waybar  # sway restarts it on reload, picking up the new colors
swaymsg reload
makoctl reload

# foot only reads its colors at startup, so send the new ones to open terminals
fc() { sed -n "s/^$1=//p" "$THEME_DIR/foot-colors.ini" | head -1; }
ALPHA=$(sed -n 's/^alpha=0\.//p' "$HOME/.config/foot/foot.ini" | tail -1)
SEQ="\e]10;#$(fc foreground)\e\\\\\e]11;[${ALPHA:-85}]#$(fc background)\e\\\\"
for i in 0 1 2 3 4 5 6 7; do
    SEQ+="\e]4;$i;#$(fc regular$i)\e\\\\\e]4;$((i + 8));#$(fc bright$i)\e\\\\"
done
for pid in $(pgrep -x foot); do
    for tty in $(ps -o tty= --ppid "$pid" | sort -u); do
        [[ $tty == pts/* ]] && printf '%b' "$SEQ" > "/dev/$tty"
    done
done

notify-send -u normal -a "Theme Engine" "Theme Switched" "Active theme is now: $THEME"