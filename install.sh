#!/bin/bash
# Set up the sway rice on a fresh Debian install.
#
#   ./install.sh            everything below, in order
#   ./install.sh packages   apt packages + tools not in Debian (starship, satty, helix, yazi)
#   ./install.sh builds     SwayFX (blur, rounded corners) and rofi, built into ~/.local/opt
#   ./install.sh fonts      Iosevka / JetBrainsMono / Symbols Nerd Fonts, IBM Plex Sans Arabic, VT323
#   ./install.sh shell      oh-my-zsh + plugins, zsh as login shell
#   ./install.sh links      symlink home/ into $HOME (existing files are backed up)
#   ./install.sh theme      apply the theme and GTK settings
#   ./install.sh session    "Sway (NVIDIA Optimized)" login session
#   ./install.sh nvidia     NVIDIA driver (enables contrib/non-free)
#   ./install.sh nvidia-repo  newer NVIDIA driver from NVIDIA's own apt repo (not run by default)
#   ./install.sh greeter    greetd + tuigreet login screen
#
# Every step is safe to re-run. GNOME stays installed and selectable at login.

set -uo pipefail

DOTFILES="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
THEME="${THEME:-rose-pine}"
BIN="$HOME/.local/bin"

say()  { printf '\n\033[1;35m==> %s\033[0m\n' "$*"; }
warn() { printf '\033[1;33m  ! %s\033[0m\n' "$*"; }
ask()  { read -rp "$1 [y/N] " r; [[ $r == [yY]* ]]; }

APT_PACKAGES=(
    # sway desktop
    sway swaybg gtklock swaylock swayidle waybar foot fuzzel mako-notifier libnotify-bin
    wl-clipboard cliphist grim slurp wl-mirror brightnessctl jq psmisc xwayland
    xdg-desktop-portal xdg-desktop-portal-wlr xdg-desktop-portal-gtk
    gnome-keyring libpam-gnome-keyring
    dconf-gsettings-backend libglib2.0-bin
    # clipboard.sh image previews
    python3-gi gir1.2-gdkpixbuf-2.0
    # screenshot-menu.sh editor, blurred lock screen wallpaper
    swappy ffmpeg
    # sticky-note
    gir1.2-gtk-3.0 gir1.2-gtklayershell-0.1
    # audio / network / bluetooth
    pipewire pipewire-pulse pipewire-audio pipewire-bin wireplumber
    network-manager network-manager-gnome wpasupplicant bluez
    # look (yaru-theme-sound: mako's notification sound)
    yaru-theme-gtk yaru-theme-icon yaru-theme-sound adwaita-icon-theme
    fonts-noto-core fonts-noto-color-emoji fontconfig
    # shell & terminal tools
    zsh tmux fzf ripgrep zoxide btop kitty gh git curl wget unzip xz-utils
    python3 python3-rich pipx starship hx
    # apps that came with the GNOME install; listed so removing GNOME keeps them
    firefox-esr xdg-user-dirs xdg-utils
    # not packaged in Debian 13, installed from GitHub releases below
    satty
)

# Download the newest GitHub release asset whose name matches a regex, print the file path
gh_release() {
    local repo=$1 pattern=$2 url out
    url=$(curl -fsSL "https://api.github.com/repos/$repo/releases/latest" \
        | jq -r --arg p "$pattern" '.assets[] | select(.name | test($p)) | .browser_download_url' | head -n1)
    [ -z "$url" ] && { warn "no release asset in $repo matching $pattern"; return 1; }
    out="$(mktemp -d)/$(basename "$url")"
    curl -fsSL -o "$out" "$url" && echo "$out"
}

step_packages() {
    say "apt packages"
    sudo apt-get update
    local available=() missing=()
    for p in "${APT_PACKAGES[@]}"; do
        if apt-cache show "$p" >/dev/null 2>&1; then available+=("$p"); else missing+=("$p"); fi
    done
    sudo apt-get install -y "${available[@]}"
    [ ${#missing[@]} -gt 0 ] && warn "not in apt, handled below if possible: ${missing[*]}"

    mkdir -p "$BIN"

    if ! command -v satty >/dev/null; then
        say "satty (screenshot editor)"
        local f; f=$(gh_release gabm/Satty 'x86_64.*linux.*\.tar\.gz$') && {
            local d; d=$(dirname "$f"); tar -xzf "$f" -C "$d"
            install -m755 "$(find "$d" -type f -name satty | head -n1)" "$BIN/satty"
        }
        sudo apt-get install -y libgtk-4-1 libadwaita-1-0 >/dev/null 2>&1
    fi

    if ! command -v hx >/dev/null; then
        say "helix"
        local f; f=$(gh_release helix-editor/helix 'x86_64-linux\.tar\.xz$') && {
            rm -rf "$HOME/.local/share/helix-bin" && mkdir -p "$HOME/.local/share/helix-bin"
            tar -xJf "$f" -C "$HOME/.local/share/helix-bin" --strip-components=1
            ln -sf "$HOME/.local/share/helix-bin/hx" "$BIN/hx"
        }
    fi

    if ! command -v yazi >/dev/null; then
        say "yazi (file manager)"
        local f; f=$(gh_release sxyazi/yazi 'yazi-x86_64-unknown-linux-gnu\.zip$') && {
            local d; d=$(dirname "$f"); unzip -oq "$f" -d "$d"
            install -m755 "$(find "$d" -type f -name yazi | head -n1)" "$BIN/yazi"
            install -m755 "$(find "$d" -type f -name ya | head -n1)" "$BIN/ya"
        }
    fi

    # brightnessctl needs write access to the backlight
    sudo usermod -aG video "$USER"
}

# SwayFX and rofi for Wayland aren't in Debian 13, so build them. Each gets its own
# folder in ~/.local/opt; stock sway and fuzzel stay installed as the fallback.
# SwayFX 0.5.3 is the newest that works with Debian 13's libdrm and pixman (0.6 doesn't).
# To rebuild one: rm -r ~/.local/opt/swayfx (or rofi), then ./install.sh builds
OPT="${OPT:-$HOME/.local/opt}"
SWAYFX=0.5.3 SCENEFX=0.4.1 WLROOTS=0.19.3
ROFI=2.1.2 ROFI_SHA256=c56efd8fa64c20c847d9cfeac6ffbc94190196e7c8b64104b90fe7b57c679555

BUILD_PACKAGES=(
    build-essential meson ninja-build pkg-config cmake scdoc flex bison
    wayland-protocols libwayland-dev libpcre2-dev libjson-c-dev libpango1.0-dev
    libcairo2-dev libgdk-pixbuf-2.0-dev libdrm-dev libgbm-dev libgles2-mesa-dev
    libinput-dev libevdev-dev libseat-dev libudev-dev libsystemd-dev libxkbcommon-dev
    libpixman-1-dev liblcms2-dev libliftoff-dev libdisplay-info-dev hwdata
    libvulkan-dev glslang-tools
    libxcb-dri3-dev libxcb-present-dev libxcb-res0-dev libxcb-render-util0-dev
    libxcb-ewmh-dev libxcb-icccm4-dev libxcb-composite0-dev libxcb-xfixes0-dev
    libxcb-xinput-dev libxcb-errors-dev
)

build_swayfx() (
    set -e
    src=$(mktemp -d); trap 'rm -rf "$src"' EXIT
    clone() { git -c advice.detachedHead=false clone -q --depth 1 -b "$1" "$2" "$3"; }
    clone "$SWAYFX" https://github.com/WillPower3309/swayfx.git "$src/swayfx"
    clone "$SCENEFX" https://github.com/wlrfx/scenefx.git "$src/swayfx/subprojects/scenefx"
    clone "$WLROOTS" https://gitlab.freedesktop.org/wlroots/wlroots.git "$src/swayfx/subprojects/wlroots"
    cd "$src/swayfx"
    # rpath: its own wlroots and scenefx live in the same folder
    export LDFLAGS="${LDFLAGS:-} -Wl,-rpath,$OPT/swayfx/lib"
    meson setup build --prefix="$OPT/swayfx" --libdir=lib --sysconfdir="$OPT/swayfx/etc" \
        --buildtype=release -Dwerror=false -Dwlroots:werror=false -Dscenefx:werror=false \
        -Dwlroots:examples=false -Dscenefx:examples=false -Dwlroots:xwayland=enabled
    ninja -C build install
)

build_rofi() (
    set -e
    src=$(mktemp -d); trap 'rm -rf "$src"' EXIT
    cd "$src"
    curl -fsSLO "https://github.com/davatorium/rofi/releases/download/$ROFI/rofi-$ROFI.tar.xz"
    echo "$ROFI_SHA256  rofi-$ROFI.tar.xz" | sha256sum -c --quiet
    tar -xJf "rofi-$ROFI.tar.xz" --strip-components=1
    meson setup build --prefix="$OPT/rofi" --libdir=lib --buildtype=release \
        -Dwayland=enabled -Dxcb=disabled -Dcheck=disabled -Dimdkit=false
    ninja -C build install
)

step_builds() {
    say "SwayFX and rofi"
    local todo=() name log
    [ -x "$OPT/swayfx/bin/sway" ] || todo+=(swayfx)
    [ -x "$OPT/rofi/bin/rofi" ] || todo+=(rofi)
    if [ ${#todo[@]} -eq 0 ]; then echo "  already built"; return 0; fi
    sudo apt-get install -y "${BUILD_PACKAGES[@]}" || { warn "build packages failed to install"; return 1; }
    for name in "${todo[@]}"; do
        echo "  building $name"
        log="$HOME/.cache/build-$name.log"; mkdir -p "$HOME/.cache"
        # "if" would switch off set -e inside the function, so check $? instead
        "build_$name" >"$log" 2>&1
        if [ $? -eq 0 ]; then echo "  $name installed"; else warn "$name failed, see $log"; fi
    done
}

step_fonts() {
    say "Fonts"
    local dir="$HOME/.local/share/fonts"
    mkdir -p "$dir"
    for font in Iosevka JetBrainsMono NerdFontsSymbolsOnly; do
        if [ -d "$dir/$font" ]; then echo "  $font already installed"; continue; fi
        echo "  downloading $font"
        mkdir -p "$dir/$font"
        curl -fsSL "https://github.com/ryanoasis/nerd-fonts/releases/latest/download/$font.tar.xz" \
            | tar -xJ -C "$dir/$font" || warn "failed to download $font"
    done

    # Arabic font used by home/.config/fontconfig/fonts.conf
    local plex="$dir/IBMPlexSansArabic" file
    mkdir -p "$plex"
    for file in IBMPlexSansArabic-{Thin,ExtraLight,Light,Regular,Medium,SemiBold,Bold}.ttf OFL.txt; do
        [ -s "$plex/$file" ] && continue
        echo "  downloading $file"
        curl -fsSL -o "$plex/$file" "https://raw.githubusercontent.com/google/fonts/main/ofl/ibmplexsansarabic/$file" \
            || { rm -f "$plex/$file"; warn "failed to download $file"; }
    done

    # Fonts of the synthwave theme
    local extra="$dir/Synthwave" src
    mkdir -p "$extra"
    for src in 'orbitron/Orbitron%5Bwght%5D.ttf' 'exo2/Exo2%5Bwght%5D.ttf' 'sharetechmono/ShareTechMono-Regular.ttf'; do
        file=${src#*/}; file=${file/\%5B*\%5D/}   # without the [wght] part
        [ -s "$extra/$file" ] && continue
        echo "  downloading $file"
        curl -fsSL -o "$extra/$file" "https://raw.githubusercontent.com/google/fonts/main/ofl/$src" \
            || { rm -f "$extra/$file"; warn "failed to download $file"; }
    done

    # Terminus Bold for the classic theme (Nerd Fonts call it Terminess)
    if [ ! -s "$dir/Terminus/TerminessNerdFont-Bold.ttf" ]; then
        echo "  downloading Terminus"
        mkdir -p "$dir/Terminus"
        curl -fsSL "https://github.com/ryanoasis/nerd-fonts/releases/latest/download/Terminus.tar.xz" \
            | tar -xJ -C "$dir/Terminus" TerminessNerdFont-Bold.ttf LICENSE.txt || warn "failed to download Terminus"
    fi

    # Old terminal font for the terminal lock screen
    local vt="$dir/VT323"
    mkdir -p "$vt"
    for file in VT323-Regular.ttf OFL.txt; do
        [ -s "$vt/$file" ] && continue
        echo "  downloading $file"
        curl -fsSL -o "$vt/$file" "https://raw.githubusercontent.com/google/fonts/main/ofl/vt323/$file" \
            || { rm -f "$vt/$file"; warn "failed to download $file"; }
    done
    fc-cache -f >/dev/null
}

step_shell() {
    say "oh-my-zsh"
    [ -d "$HOME/.oh-my-zsh" ] || git clone --depth 1 https://github.com/ohmyzsh/ohmyzsh.git "$HOME/.oh-my-zsh"
    local plugins="$HOME/.oh-my-zsh/custom/plugins"
    for repo in zsh-users/zsh-autosuggestions zsh-users/zsh-syntax-highlighting zsh-users/zsh-history-substring-search; do
        [ -d "$plugins/${repo#*/}" ] || git clone --depth 1 "https://github.com/$repo.git" "$plugins/${repo#*/}"
    done
    if [ "$(getent passwd "$USER" | cut -d: -f7)" != "$(command -v zsh)" ]; then
        chsh -s "$(command -v zsh)"
    fi
}

step_links() {
    say "linking dotfiles"
    local backup="$HOME/.dotfiles-backup/$(date +%Y%m%d-%H%M%S)" src rel target
    while IFS= read -r -d '' src; do
        rel="${src#"$DOTFILES/home/"}"
        target="$HOME/$rel"
        [ "$(readlink "$target")" = "$src" ] && continue
        if [ -e "$target" ] || [ -L "$target" ]; then
            mkdir -p "$backup/$(dirname "$rel")"
            mv "$target" "$backup/$rel"
        fi
        mkdir -p "$(dirname "$target")"
        ln -s "$src" "$target"
        echo "  $rel"
    done < <(find "$DOTFILES/home" \( -type f -o -type l \) -print0)
    [ -d "$backup" ] && echo "  old files moved to $backup"

    # sway includes this before display.sh has generated it
    touch "$HOME/.config/sway/display-workspaces.conf"
}

step_theme() {
    say "theme: $THEME"
    local current; current=$(basename "$(readlink "$HOME/.config/themes/current" 2>/dev/null)")
    # switch-theme.sh also sets the GTK theme, icons and fonts
    local bus=()
    [ -z "${DBUS_SESSION_BUS_ADDRESS:-}" ] && bus=(dbus-run-session --)
    "${bus[@]}" "$HOME/.config/themes/switch-theme.sh" "${current:-$THEME}"

    local gs="gsettings"
    [ -z "${DBUS_SESSION_BUS_ADDRESS:-}" ] && gs="dbus-run-session -- gsettings"
    $gs set org.gnome.desktop.interface cursor-theme 'Adwaita'
    $gs set org.gnome.desktop.interface color-scheme 'prefer-dark'
}

step_session() {
    say "sway-nvidia login session"
    sudo tee /usr/share/wayland-sessions/sway-nvidia.desktop >/dev/null <<EOF
[Desktop Entry]
Name=Sway (NVIDIA Optimized)
Comment=An i3-compatible Wayland compositor with NVIDIA fixes
Exec=$HOME/.local/bin/sway-nvidia
Type=Application
EOF
}

step_nvidia() {
    say "NVIDIA driver"
    ask "Install the proprietary NVIDIA driver (adds contrib/non-free to apt)?" || return 0
    if [ -f /etc/apt/sources.list.d/debian.sources ]; then
        sudo sed -i.bak -E '/^Components:/{/contrib/!s/main/main contrib/; /non-free( |$)/!s/$/ non-free/}' \
            /etc/apt/sources.list.d/debian.sources
    fi
    if [ -f /etc/apt/sources.list ]; then
        sudo sed -i.bak -E '/^deb/{/contrib/!s/ main/ main contrib/; / non-free( |$)/!s/$/ non-free/}' /etc/apt/sources.list
    fi
    sudo apt-get update
    sudo apt-get install -y linux-headers-amd64 nvidia-driver firmware-misc-nonfree
    # Needed for NVreg_PreserveVideoMemoryAllocations (suspend/resume); not packaged in every release
    if apt-cache show nvidia-suspend-common >/dev/null 2>&1; then
        sudo apt-get install -y nvidia-suspend-common
        sudo systemctl enable nvidia-suspend.service nvidia-hibernate.service nvidia-resume.service
    fi
    sudo install -m644 "$DOTFILES/system/nvidia.conf" /etc/modprobe.d/nvidia-rice.conf
    sudo update-initramfs -u
    warn "reboot to load the NVIDIA driver"
}

step_greeter() {
    say "greetd login screen"
    ask "Use greetd + tuigreet as the login screen instead of GDM (GNOME stays installed)?" || return 0
    sudo apt-get install -y greetd tuigreet
    sed "s|@BIN@|$BIN|g" "$DOTFILES/system/greetd-config.toml" | sudo tee /etc/greetd/config.toml >/dev/null
    sudo chmod 644 /etc/greetd/config.toml
    # display-manager.service points at gdm3 (Debian links it by hand, so `disable gdm3`
    # does nothing); --force repoints that alias to greetd. GDM stays installed.
    sudo systemctl enable --force greetd
    echo /usr/sbin/greetd | sudo tee /etc/X11/default-display-manager >/dev/null
    echo "  GNOME is still listed in the login menu as a fallback."
    echo "  To go back to GDM: sudo ln -sf /lib/systemd/system/gdm3.service /etc/systemd/system/display-manager.service"
}

# Debian 13 ships driver 550, which has no explicit sync: on a hybrid laptop the
# NVIDIA-driven HDMI screen glitches whenever sway redraws. 555+ fixes that, so
# take the driver from NVIDIA's repo, held on one branch (bump NV_BRANCH to move).
NV_BRANCH=615
NV_REPO=https://developer.download.nvidia.com/compute/cuda/repos/debian13/x86_64
step_nvidia_repo() {
    say "NVIDIA $NV_BRANCH driver from NVIDIA's repo"
    ask "Replace Debian's NVIDIA driver with $NV_BRANCH from NVIDIA's apt repo?" || return 0
    local tmp
    tmp=$(mktemp -d)
    curl -fsSL -o "$tmp/cuda-keyring.deb" "$NV_REPO/cuda-keyring_1.1-1_all.deb" || { warn "download failed"; return 1; }
    sudo dpkg -i "$tmp/cuda-keyring.deb"
    rm -rf "$tmp"
    sudo apt-get update
    # Package names overlap with Debian's; remove Debian's set so none of it lingers
    sudo apt-get purge -y '~nnvidia' '~nlibcuda' '~nlibnvcuvid'
    if ! sudo apt-get install -y "nvidia-driver-pinning-$NV_BRANCH" nvidia-open linux-headers-amd64; then
        warn "install failed; back to Debian's driver: sudo apt-get purge cuda-keyring && sudo apt-get update && sudo apt-get install nvidia-driver"
        return 1
    fi
    # No nvidia-suspend-common here: in NVIDIA's repo it's a dummy that conflicts
    # with nvidia-driver, so installing it removes the driver
    sudo install -m644 "$DOTFILES/system/nvidia.conf" /etc/modprobe.d/nvidia-rice.conf
    sudo update-initramfs -u
    warn "reboot to load the NVIDIA $NV_BRANCH driver"
}

ALL=(packages builds fonts shell links theme session nvidia greeter)
steps=("$@"); [ ${#steps[@]} -eq 0 ] && steps=("${ALL[@]}")
for s in "${steps[@]}"; do
    f="step_${s//-/_}"
    if declare -f "$f" >/dev/null; then "$f"; else warn "unknown step: $s"; exit 1; fi
done
say "done — log out and pick \"Sway (NVIDIA Optimized)\""
