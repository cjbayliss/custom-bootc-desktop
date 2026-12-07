FROM quay.io/fedora/fedora-bootc:45

# Each dnf RUN is its own layer and must clean its own cache, otherwise the
# downloaded RPMs and repo metadata stay baked into that layer forever: the
# dnf clean all in a later layer only whiteouts the files, the bytes are
# still downloaded by every client. Layers are ordered most-stable first so
# a change to a volatile layer never invalidates the big ones below it.

# base
RUN dnf -y install \
        glibc-langpack-en \
        NetworkManager \
        NetworkManager-wifi \
        bluez \
        nftables \
        openssh-server \
        rsync \
        wpa_supplicant \
    && dnf clean all \
    && rm -rf /var/cache

# wifi + bluetooth firmware: hundreds of MB, almost never changes, so keep
# it early where desktop/config changes can't invalidate it
RUN dnf -y install \
        atheros-firmware \
        brcmfmac-firmware \
        iwlbluetooth-firmware \
        iwlwifi-mvm-firmware \
        mt7xxx-firmware \
        nxpwireless-firmware \
        realtek-firmware \
    && dnf clean all \
    && rm -rf /var/cache

# needed for brew: stable toolchain, own layer
RUN dnf -y install \
        automake \
        gcc \
        gcc-c++ \
        git \
        kernel-devel \
        make \
    && dnf clean all \
    && rm -rf /var/cache

# noto covers most scripts in use.
RUN dnf -y install \
        google-noto-color-emoji-fonts \
        google-noto-fonts-all \
        google-noto-sans-cjk-vf-fonts \
        google-noto-serif-cjk-vf-fonts \
    && dnf clean all \
    && rm -rf /var/cache

# ghostty is not in fedora repos; enable the COPR and pull it from there.
# Do the copr setup and the desktop install in one layer so a change to
# either only invalidates this one layer.
RUN dnf -y install dnf5-plugins \
    && dnf -y copr enable scottames/ghostty \
    && dnf -y install \
        blueman \
        darkman \
        fcitx5 \
        fcitx5-gtk \
        ghostty \
        j4-dmenu-desktop \
        jetbrains-mono-fonts \
        niri \
        pipewire-alsa \
        pipewire-pulseaudio \
        playerctl \
        waybar \
        wireplumber \
        wl-clipboard \
        wlsunset \
        wmenu \
        xdg-desktop-portal-gnome \
        xdg-desktop-portal-gtk \
        xsel \
        xwayland-satellite \
    && dnf clean all \
    && rm -rf /var/cache

# portaudio is a runtime dependency of some third-party programs
RUN dnf -y install portaudio \
    && dnf clean all \
    && rm -rf /var/cache

# flatpak; the polkit rule in etc/polkit-1/rules.d/ denies all system-wide
# installs, updates and repo changes so only per-user installs are possible
RUN dnf -y install flatpak \
    && dnf clean all \
    && rm -rf /var/cache

# login manager
RUN dnf -y install \
        greetd \
        tuigreet \
    && dnf clean all \
    && rm -rf /var/cache

# unprivileged user greetd runs the greeter as
RUN mkdir -p /usr/lib/sysusers.d \
    && printf 'u greeter - "greetd greeter user" /var/lib/greeter /sbin/nologin\n' \
        > /usr/lib/sysusers.d/greeter-user.conf \
    && systemd-sysusers /usr/lib/sysusers.d/greeter-user.conf

# input method environment for fcitx5 (see etc/environment)
COPY etc/environment /etc/environment

# systemd-resolved as the mDNS responder: answers <hostname>.local (udp/5353)
RUN mkdir -p /etc/systemd/resolved.conf.d \
    && printf '[Resolve]\nMulticastDNS=yes\n' > /etc/systemd/resolved.conf.d/90-mdns.conf

COPY etc/sysconfig/nftables.nft /etc/sysconfig/nftables.conf
RUN systemctl enable nftables.service

# system-wide niri + waybar config
COPY etc/niri/config.kdl /etc/niri/config.kdl
COPY etc/greetd/config.toml /etc/greetd/config.toml
COPY etc/xdg/waybar/ /etc/xdg/waybar/

# flatpak: deny system-wide installs, updates and repo changes
COPY etc/polkit-1/rules.d/ /etc/polkit-1/rules.d/

# session daemons as systemd user units; waybar.service ships with the
# waybar package, the rest are ours. --global enables them for every user.
COPY etc/systemd/user/ /usr/lib/systemd/user/
RUN systemctl --global enable waybar.service wlsunset.service fcitx5.service clipboard-sync.service flathub-remote.service darkman.service

RUN systemctl enable greetd.service

RUN systemctl enable bluetooth.service

RUN systemctl enable sshd.service

RUN systemctl enable systemd-resolved.service

RUN ln -sf /dev/null /usr/lib/systemd/system/systemd-remount-fs.service
