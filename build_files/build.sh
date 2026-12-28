#!/bin/bash

set -ouex pipefail

BJNP_VERSION="2.0.3"
BJNP_URL="https://sourceforge.net/projects/cups-bjnp/files/cups-bjnp/${BJNP_VERSION}/cups-bjnp-${BJNP_VERSION}.tar.gz/download"
WORKDIR="$(mktemp -d)"

cleanup() {
    rm -rf "${WORKDIR}"
}
trap cleanup EXIT

# Copy the contents of system_files/ of the git repo to /
cp -avf "/ctx/system_files"/. /

# Brew Setup

systemctl preset brew-setup.service
systemctl preset brew-update.timer
systemctl preset brew-upgrade.timer

# Flatpak Setup
systemctl enable install-default-flatpaks.service

# GNOME Setup
dnf install -y gnome-shell-extension-appindicator

cat << 'EOF' > /usr/share/glib-2.0/schemas/zz1-enable-appindicator.gschema.override
[org.gnome.shell]
enabled-extensions=['appindicatorsupport@https://gmail.com']
EOF

glib-compile-schemas /usr/share/glib-2.0/schemas/


# VSCode

rpm --import https://packages.microsoft.com/keys/microsoft.asc

cat << 'EOF' > /etc/yum.repos.d/vscode.repo
[code]
name=Visual Studio Code
baseurl=https://packages.microsoft.com/yumrepos/vscode
enabled=1
autorefresh=1
type=rpm-md
gpgcheck=1
gpgkey=https://packages.microsoft.com/keys/microsoft.asc
EOF

dnf install -y code
rm -f /etc/yum.repos.d/vscode.repo

# Docker

curl -fsSL https://download.docker.com/linux/fedora/docker-ce.repo -o /etc/yum.repos.d/docker-ce.repo
dnf install -y docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin
rm -f /etc/yum.repos.d/docker-ce.repo

systemctl enable docker.service

# Steam

dnf config-manager addrepo --from-repofile=https://negativo17.org/repos/fedora-steam.repo
dnf install -y steam
rm -f /etc/yum.repos.d/fedora-steam.repo

# Mullvad VPN

curl -fsSL https://repository.mullvad.net/rpm/stable/mullvad.repo -o /etc/yum.repos.d/mullvad.repo
rm -f /opt && mkdir -p /opt /usr/lib/opt \
    && dnf install -y mullvad-vpn \
    && mv "/opt/Mullvad VPN" "/usr/lib/opt/Mullvad VPN" \
    && rm -rf /opt && ln -s /var/opt /opt
rm -f /etc/yum.repos.d/mullvad.repo

echo 'L+ "/var/opt/Mullvad VPN" - - - - "/usr/lib/opt/Mullvad VPN"' \
  > /usr/lib/tmpfiles.d/mullvad-opt.conf

systemctl enable mullvad-daemon.service

# CUPS BJNP

dnf -y install --setopt=install_weak_deps=False gcc make cups-devel curl tar
curl -fL "${BJNP_URL}" -o "${WORKDIR}/cups-bjnp.tar.gz"
tar -xzf "${WORKDIR}/cups-bjnp.tar.gz" -C "${WORKDIR}"

pushd "${WORKDIR}/cups-bjnp-${BJNP_VERSION}" > /dev/null
./configure --with-cupsbackenddir=/usr/lib/cups/backend --disable-Werror --prefix='/usr'
make -j"$(nproc)"
make install
popd > /dev/null

chmod 0755 /usr/lib/cups/backend/bjnp

dnf -y remove gcc make cups-devel
dnf -y autoremove

systemctl enable cups firewalld
firewall-offline-cmd --zone=public --add-port=8611/tcp --add-port=8611/udp

# Final cleanup
dnf clean all
rm -rf /var/cache/dnf /var/cache/libdnf5
