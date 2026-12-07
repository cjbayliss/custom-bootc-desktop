FROM quay.io/fedora/fedora-bootc:45

# base
RUN dnf -y install \
        glibc-langpack-en \
        NetworkManager \
        NetworkManager-wifi \
        bluez \
        nftables \
        openssh-server \
        rsync \
        wpa_supplicant

# ghostty is not in fedora repos; enable the COPR and pull it from there
RUN dnf -y install dnf5-plugins \
    && dnf -y copr enable scottames/ghostty

# desktop
RUN dnf -y install \
        blueman \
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
        xwayland-satellite

# portaudio is a runtime dependency of some third-party programs
RUN dnf -y install portaudio

# flatpak; the polkit rule in etc/polkit-1/rules.d/ denies all system-wide
# installs, updates and repo changes so only per-user installs are possible
RUN dnf -y install flatpak

# login manager
RUN dnf -y install \
        greetd \
        tuigreet

# unprivileged user greetd runs the greeter as
RUN mkdir -p /usr/lib/sysusers.d \
    && printf 'u greeter - "greetd greeter user" /var/lib/greeter /sbin/nologin\n' \
        > /usr/lib/sysusers.d/greeter-user.conf \
    && systemd-sysusers /usr/lib/sysusers.d/greeter-user.conf

# wifi + bluetooth firmware
RUN dnf -y install \
        atheros-firmware \
        brcmfmac-firmware \
        iwlbluetooth-firmware \
        iwlwifi-mvm-firmware \
        mt7xxx-firmware \
        nxpwireless-firmware \
        realtek-firmware

# needed for brew
RUN dnf -y install \
        automake \
        gcc \
        gcc-c++ \
        git \
        kernel-devel \
        make \
    && dnf clean all \
    && rm -rf /var/cache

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
RUN systemctl --global enable waybar.service wlsunset.service fcitx5.service clipboard-sync.service flathub-remote.service

RUN systemctl enable greetd.service

RUN systemctl enable bluetooth.service

RUN systemctl enable sshd.service

RUN systemctl enable systemd-resolved.service

RUN ln -sf /dev/null /usr/lib/systemd/system/systemd-remount-fs.service
