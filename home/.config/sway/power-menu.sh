#!/bin/bash
# Power menu for the waybar power button

CHOICE=$(printf '%s\n' "󰌾  Lock" "󰏘  Lock screen style" "󰤄  Suspend" "󰍃  Log out" "󰜉  Reboot" "󰐥  Shut down" \
    | ~/.local/bin/launcher -d -p "󰐥   " --lines 6 -w 22)

case "$CHOICE" in
    *Lock)       ~/.config/gtklock/lock.sh ;;
    *style)      ~/.config/gtklock/lock.sh pick ;;
    *Suspend)    ~/.config/gtklock/lock.sh && systemctl suspend ;;
    *"Log out")  swaymsg exit ;;
    *Reboot)     systemctl reboot ;;
    *"Shut down") systemctl poweroff ;;
esac
