# dotfiles

Sway rice: SwayFX · waybar · foot · rofi · mako · gtklock · satty · starship · oh-my-zsh,
with 13 switchable themes (`Alt+T` or `theme <name>`). `synthwave` and `classic` also change the font
and prompt, `synthwave` the wallpaper too; see `themes/synthwave/settings` to do that in another theme.

## Fresh Debian install

1. Install Debian with the netinst image. In the "Software selection" step **untick every
   desktop environment**, keep only *standard system utilities*.
2. Log in on the TTY, then:

   ```sh
   sudo apt install git
   git clone <this repo> ~/dotfiles
   cd ~/dotfiles && ./install.sh
   ```

3. Put secrets / machine-only stuff in `~/.zshrc.local` (sourced by `.zshrc`, never committed).
4. Reboot and choose **Sway (NVIDIA Optimized)** at the login screen.

### Already have Debian with GNOME?

Just run `./install.sh` from a terminal in GNOME. GNOME isn't touched: GDM gets replaced by
greetd as the login screen, but GNOME is still in its session list as a fallback. Symlinks
point into this repo folder, so don't move or delete it afterwards.

Steps can be run one at a time: `./install.sh links`, `./install.sh fonts`, … (see the top of `install.sh`).

## Layout

| Path | What |
| --- | --- |
| `home/` | Mirrors `$HOME`. Every file is symlinked into place, so editing `~/.config/...` edits the repo. |
| `system/` | Files for `/etc` (NVIDIA modprobe options, greetd config). |
| `packages/` | What was installed on the old Ubuntu, for reference (apt + snaps). |

Generated per machine and ignored by git: `themes/current`, `starship.toml`, `fuzzel/fuzzel.ini`,
`mako/config`, `rofi/colors.rasi`, `rofi/theme.rasi`, `swaylock/config` (built by `switch-theme.sh`), and sway's display `*.state` files.

## Lock screen

`Super+Escape` locks, `Super+Shift+Escape` picks a style. Each style is one CSS file in
`home/.config/gtklock/styles`, with its clock format and position in the first comment (see `lock.sh`).
If gtklock isn't installed or fails, `lock.sh` uses swaylock.
swayidle (in `sway/config`) also locks after 5 idle minutes and before sleep.

## SwayFX

`./install.sh builds` builds SwayFX and rofi into `~/.local/opt`. The login session uses SwayFX
with `sway/config-fx`, which is the normal `sway/config` plus `sway/effects` (blur, corners,
shadows, opacity). If SwayFX fails at startup it falls back to stock sway; to always use stock
sway: `touch ~/.config/sway/stock`.

## Adding a new config

```sh
mkdir -p ~/dotfiles/home/.config/foo
mv ~/.config/foo/foo.conf ~/dotfiles/home/.config/foo/
cd ~/dotfiles && ./install.sh links
```

## Not automated

Apps that were snaps on Ubuntu (Brave, VS Code, Discord, Spotify, Zoom, Todoist) — install them from
Flatpak/Flathub or their own `.deb` repos. `packages/ubuntu-apt-manual.txt` lists the rest.
