#!/bin/bash

#   The install command shown in leigod steamdeck plugin
# installing steps.
INSTALL_CMD='curl route-turn.xxghh.biz/plugin_install.sh | sudo sh'
LEIGOD_SYSTEMD_UNIT='leigod_plguin.service'

echo "Installing sandbox..."

echo "- Installing sandbox files..."
sudo -p mkdir /opt/leigod
sudo cp -r src/sandbox /opt/leigod

echo "- Patching leigod systemd unit..."
drop_in_dir="/etc/systemd/system/${LEIGOD_SYSTEMD_UNIT}.d"
sudo cp .systemd/10-sandbox.conf $drop_in_dir

echo "Calling Leigod install command in sandbox..."
sudo systemd-run \
  --unit=tmp-leigod-install.service \
  --property=ProtectSystem=strict \
  --property=ProtectHome=tmpfs \
  --property=BindPaths=/opt/leigod:/home/leigod \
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
  --property=BindReadOnlyPaths=/opt/leigod/sandbox/fake_mac:/sys/class/net/wlan0/address \
  sh -c ${INSTALL_CMD}
