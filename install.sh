#!/bin/bash

#   The install command shown in leigod steamdeck plugin
# installing steps.
INSTALL_CMD="curl route-turn.xxghh.biz/plugin_install.sh | sudo sh"
LEIGOD_SYSTEMD_UNIT='leigod_plugin.service'

echo "Installing sandbox..."

echo "Installing sandbox files..."
sudo mkdir -p /opt/leigod/home
sudo cp -r src/sandbox /opt/leigod
sudo cp -r src/scripts /opt/leigod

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
    sh -c "${INSTALL_CMD}"

echo "Patching leigod systemd unit..."
if [ ! -e "/etc/systemd/system/${LEIGOD_SYSTEMD_UNIT}" ]; then
    echo "ERROR: Target systemd unit file not detected!"
    echo "       Please check whether leigod installer is runed successfully!"
fi
drop_in_dir="/etc/systemd/system/${LEIGOD_SYSTEMD_UNIT}.d"
sudo mkdir ${drop_in_dir}
sudo cp src/systemd/10-sandbox.conf $drop_in_dir
