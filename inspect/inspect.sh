#!/bin/bash

WAN_IF="wlp0s20f3"
SUBNET="192.168.100.0"
CIDR_PREFIX="30"
CONTAINER_IP="192.168.100.2"
HOST_IP="192.168.100.1"

if ! systemd-nspawn --version > /dev/null 2>&1 ; then
    echo "systemd-nspawn not installed!"
    exit 1
fi

if [ "$UID" != '0' ]; then
    echo "Elevating priviledge with sudo"
    sudo "$0"
    exit $?
fi


# Creating test environment base on current system
echo "正在基于当前系统创建测试环境..."

if ! [ -d "merged" -a -d "upper" -a -d "work" ] ; then
    echo "    正在创建文件夹..."
    mkdir {merged,upper,work} > /dev/null 2>&1
fi

echo "- 挂载 overlayfs..."
mount -t overlay -o lowerdir=/,upperdir=./upper,workdir=./work overlay ./merged

if [ "$?" != '0' ] ; then
    echo "Fail to mount overlayfs!"
    exit 1
fi

echo "- 正在启动容器..."
systemd-nspawn \
  -q \
  -D ./merged \
  -M inspect \
  --network-veth \
  --restrict-address-families="AF_INET AF_INET6 AF_UNIX AF_NETLINK"\
  --bind=../src/sandbox/fake_os-release:/etc/os-release \
  --bind=../src/sandbox/fake_product_name:/sys/class/dmi/id/product_name \
  --boot \
   &>/dev/null &
sleep 10s

echo "- 设置网络接口..."
echo "  - 设置网络地址..."
systemd-run -q -M inspect ip addr add ${CONTAINER_IP}/${CIDR_PREFIX} broadcast + dev host0
ip addr add ${HOST_IP}/${CIDR_PREFIX} broadcast + dev ve-inspect

echo "  - 启用网络设备..."
systemd-run -q -M inspect ip link set up dev host0
ip link set up dev ve-inspect

echo "  - 设置路由..."
systemd-run -q -M inspect ip route add default via ${HOST_IP} dev host0
nft -f -<< EOF
table inet tmp_inspect {
    chain postrouting {
        type nat hook postrouting priority srcnat; policy accept;
        ip saddr ${SUBNET}/${CIDR_PREFIX} masquerade
    }
    chain forward {
        type filter hook forward priority filter; policy accept;
        iifname "ve-*" oifname "${WAN_IF}" accept
    }
}
EOF

if [ $(cat /proc/sys/net/ipv4/ip_forward) != '1' ]; then
    echo "  - 临时启用主机网络转发"
    sysctl net.ipv4.ip_forward=1
fi

if systemctl is-active firewalld.service &> /dev/null; then
    echo "  - 设置防火墙..."
    firewall-cmd --zone=trusted --add-source=192.168.100.0/30
fi


echo "环境创建成功!"
echo "即将进入测试环境，要退出环境，执行 poweroff 即可"
echo "    或连续按三次 'ctrl + ]' 强制退出环境"
echo "按任意键继续..."
read

machinectl shell inspect


echo "测试环境退出，执行清理..."
echo "- 正在卸载 overlayfs..."
umount ./merged

echo "- 清理路由设置"
nft delete table inet tmp_inspect

if systemctl is-active firewalld.service &> /dev/null; then
    echo "- 设置防火墙..."
    firewall-cmd --zone=trusted --remove-source=192.168.100.0/30
fi
