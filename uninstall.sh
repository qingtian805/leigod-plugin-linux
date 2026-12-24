#!/bin/sh
set -eu

UNINSTALL_CMD="sh -c /home/leigod/leigod_uninstall.sh"
LEIGOD_SYSTEMD_UNIT='leigod_plugin.service'

echo "Removing leigod systemd unit patch..."
if [ -d "/etc/systemd/system/${LEIGOD_SYSTEMD_UNIT}.d" ]; then
    sudo rm -rf /etc/systemd/system/${LEIGOD_SYSTEMD_UNIT}.d
fi

echo "Calling Leigod install command in sandbox..."
sudo systemd-run -q \
    --unit=tmp-leigod-install.service \
    --property=ProtectSystem=strict \
    --property=TemporaryFileSystem=/run:rw \
    --property=BindReadOnlyPaths=/run/systemd/resolve/stub-resolv.conf \
    --property=ReadWritePaths="/etc/systemd/system" \
    --property=ProtectHome=tmpfs \
    --property=BindPaths=/opt/leigod/home:/home/leigod \
    --property=PrivateTmp=true \
    --property=ProtectControlGroups=true \
    --property=ProtectKernelLogs=true \
    --property=ProtectClock=true \
    --property=ProtectHostname=true:steamdeck \
    --property=LockPersonality=true \
    --property=NoNewPrivileges=yes \
    --property=RestrictRealtime=true \
    --property=RestrictSUIDSGID=true \
    --property=RestrictNamespaces=true \
    --property=RemoveIPC=true \
    --property=SystemCallArchitectures=native \
    --property=BindReadOnlyPaths=/opt/leigod/sandbox/fake_product_name:/sys/class/dmi/id/product_name \
    --property=BindReadOnlyPaths=/opt/leigod/sandbox/fake_os-release:/etc/os-release \
    sh -c "${UNINSTALL_CMD}"

echo "Removing sandbox files..."
sudo rm -r /opt/leigod/{home,sandbox,scripts}
sudo rm -r /opt/leigod/
