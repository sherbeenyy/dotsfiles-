#!/bin/bash
# Prints the layout of the terminal style: a full-screen 1980s terminal, colors in terminal.css.
# lock.sh runs this on each lock, so the info is from when the screen was locked.

esc() { sed 's/&/\&amp;/g; s/</\&lt;/g; s/>/\&gt;/g; s/"/\&quot;/g'; }
label() {  # label <css name> <text> [halign]
    printf '<child><object class="GtkLabel"><property name="name">%s</property><property name="xalign">0</property>' "$1"
    printf '<property name="halign">%s</property><property name="label">%s</property></object></child>\n' "${3:-start}" "$(esc <<<"$2")"
}
row() {  # NAME ........ VALUE
    local dots='..............................'
    printf '%s %s %s\n' "$1" "${dots:${#1}}" "$2"
}

HOST=$(uname -n)
for b in /sys/class/power_supply/BAT*; do
    [ -r "$b/capacity" ] && BATTERY="$(<"$b/capacity")% $(<"$b/status")"
done
INFO=$(
    row "MEMORY TEST" "$(awk '/MemTotal/ {print $2}' /proc/meminfo)K OK"
    row "PROCESSORS" "$(nproc) ONLINE"
    row "DISK 0" "$(df --output=pcent / | tail -1 | tr -d ' ') USED"
    [ -n "$BATTERY" ] && row "POWER CELL" "$BATTERY"
    row "UPTIME" "$(uptime -p | sed 's/^up //')"
    row "SESSION" "LOCKED AT $(date '+%I:%M %p')"
)

cat <<EOF_UI
<?xml version="1.0" encoding="UTF-8"?>
<interface>
<!-- Scrolled so it can never be larger than the screen, see layout.ui -->
<object class="GtkScrolledWindow" id="window-box">
<property name="hscrollbar-policy">external</property><property name="vscrollbar-policy">external</property>
<child><object class="GtkViewport"><child>
<object class="GtkBox">
 <property name="name">window-box</property><property name="orientation">vertical</property>
 <child><object class="GtkOverlay">
  <child><object class="GtkBox"><property name="name">screen</property><property name="orientation">vertical</property>
   <child><object class="GtkBox"><property name="name">header</property>
    $(label bar "${HOST^^} SYSTEM V  RELEASE $(uname -r | cut -d+ -f1)")
    <child type="center"><object class="GtkLabel"><property name="name">bar</property><property name="label">*** LOCKED ***</property></object></child>
    <child><object class="GtkLabel"><property name="name">bar</property><property name="label">TTY01</property></object><packing><property name="pack-type">end</property></packing></child>
   </object></child>
   $(label facts "${INFO^^}")
   <child><object class="GtkBox" id="info-box"><property name="name">info-box</property><property name="orientation">vertical</property>
    <child><object class="GtkBox" id="time-box"><property name="name">time-box</property><property name="orientation">vertical</property>
     <child><object class="GtkLabel" id="clock-label"><property name="name">clock-label</property><property name="halign">start</property></object></child>
     <child><object class="GtkLabel" id="date-label"><property name="name">date-label</property><property name="halign">start</property></object></child>
    </object></child>
   </object></child>
   $(label login "$HOST login: $USER")
   <child><object class="GtkBox"><property name="name">password-line</property>
    <child><object class="GtkLabel" id="input-label"><property name="name">input-label</property><property name="label">Password: </property></object></child>
    <child><object class="GtkOverlay">
     <child><object class="GtkLabel"><property name="name">cursor</property><property name="halign">start</property><property name="label"> </property></object></child>
     <child type="overlay"><object class="GtkRevealer" id="body-revealer">
      <property name="transition-type">none</property><property name="reveal-child">0</property><property name="valign">center</property>
      <child><object class="GtkGrid" id="body-grid"><property name="name">body-grid</property>
       <child><object class="GtkEntry" id="input-field">
        <property name="name">input-field</property><property name="width-request">700</property><property name="has-frame">0</property>
        <property name="visibility">0</property><property name="invisible-char">*</property><property name="caps-lock-warning">0</property>
        <property name="input-purpose">password</property>
        <signal name="icon-release" handler="window_pw_toggle_vis"/><signal name="activate" handler="window_pw_check"/>
       </object></child>
      </object></child>
     </object></child>
     <child type="overlay"><object class="GtkRevealer" id="message-revealer"><property name="no-show-all">1</property>
      <child><object class="GtkScrolledWindow" id="message-scrolled-window"><child><object class="GtkViewport"><child>
       <object class="GtkBox" id="message-box"><property name="orientation">vertical</property></object>
      </child></object></child></object></child>
     </object></child>
    </object><packing><property name="expand">1</property></packing></child>
   </object></child>
   <child><object class="GtkBox"><property name="name">status-line</property>
    <child><object class="GtkLabel" id="error-label"><property name="name">error-label</property></object></child>
    <child><object class="GtkLabel" id="warning-label"><property name="name">warning-label</property></object></child>
    <child><object class="GtkButton" id="unlock-button"><property name="no-show-all">1</property><signal name="clicked" handler="window_pw_check"/></object></child>
   </object></child>
   <child><object class="GtkBox"><property name="name">footer</property><property name="valign">end</property>
    $(label bar "ENTER=LOGIN")
    <child type="center"><object class="GtkLabel"><property name="name">bar</property><property name="label">AUTHORIZED USERS ONLY</property></object></child>
    <child><object class="GtkLabel"><property name="name">bar</property><property name="label">VT320  9600 BAUD  8N1</property></object><packing><property name="pack-type">end</property></packing></child>
   </object><packing><property name="expand">1</property><property name="fill">1</property></packing></child>
  </object></child>
  <child type="overlay"><object class="GtkBox"><property name="name">vignette</property></object><packing><property name="pass-through">1</property></packing></child>
  <child type="overlay"><object class="GtkBox"><property name="name">scanlines</property></object><packing><property name="pass-through">1</property></packing></child>
 </object><packing><property name="expand">1</property></packing></child>
</object>
</child></object></child>
</object>
</interface>
EOF_UI
