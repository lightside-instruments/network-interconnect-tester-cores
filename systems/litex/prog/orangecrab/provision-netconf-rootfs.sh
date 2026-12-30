#!/bin/sh
# SPDX-License-Identifier: BSD-2-Clause
# Install packages into a mounted Debian riscv64 rootfs using host QEMU binfmt.
set -eu
if [ "$#" -ne 1 ] || [ "$(id -u)" -ne 0 ]; then
    echo "Usage: sudo sh $0 ROOTFS_DIRECTORY" >&2
    exit 2
fi
root=$(realpath -e -- "$1")
if [ "$root" = / ] || [ ! -f "$root/etc/debian_version" ] ||
   [ "$(chroot "$root" /usr/bin/dpkg --print-architecture)" != riscv64 ]; then
    echo "Expected a separate Debian riscv64 root filesystem: $root" >&2
    exit 2
fi

policy="$root/usr/sbin/policy-rc.d"
if find "$root/etc/ssh" -maxdepth 1 -name 'ssh_host_*_key' -print -quit 2>/dev/null | grep -q .; then
    echo "Choose a fresh image root filesystem without existing SSH host keys." >&2
    exit 2
fi
if [ ! -e "$policy" ] && [ ! -L "$policy" ]; then
    trap 'rm -f -- "$policy"' EXIT
    printf '#!/bin/sh\nexit 101\n' > "$policy"
    chmod 0755 "$policy"
fi
chroot "$root" /usr/bin/apt-get -o Acquire::Languages=none -o APT::Update::Error-Mode=any update
chroot "$root" /usr/bin/env DEBIAN_FRONTEND=noninteractive \
    /usr/bin/apt-get -o Dpkg::Use-Pty=0 -y install netconfd openssh-server
for package in netconfd openssh-server; do
    chroot "$root" /usr/bin/dpkg-query -W -f='${Status} ${Version}\n' "$package" |
        grep '^install ok installed '
done
audit=$(chroot "$root" /usr/bin/dpkg --audit)
test -z "$audit" || { printf '%s\n' "$audit" >&2; exit 1; }

# Each card made from the image needs its own SSH host key.
rm -f -- "$root"/etc/ssh/ssh_host_*_key "$root"/etc/ssh/ssh_host_*_key.pub
keygen="$root/etc/systemd/system/sshd-keygen.service.d"
mkdir -p "$keygen"
cat > "$keygen/40-orangecrab.conf" <<'UNIT'
[Unit]
ConditionFirstBoot=
ConditionPathIsReadWrite=/etc/ssh
ConditionPathIsSymbolicLink=!/etc/ssh
ConditionPathExists=!/etc/ssh/ssh_host_ed25519_key

[Service]
ExecStart=
ExecStart=/usr/bin/ssh-keygen -q -t ed25519 -N "" -f /etc/ssh/ssh_host_ed25519_key
UNIT
chroot "$root" /usr/bin/apt-get clean
