#!/bin/bash

if ! systemd-nspawn --version > /dev/null 2>&1 ; then
    echo "systemd-nspawn not installed!"
    exit 1
fi


# Creating test environment base on current system
echo "正在基于当前系统创建测试环境..."

if ! [ -d "merged" -a -d "upper" -a -d "work" ] ; then
    echo "    正在创建文件夹..."
    mkdir {merged,upper,work} > /dev/null 2>&1
fi

echo "    挂载 overlayfs..."
sudo mount -t overlay -o lowerdir=/,upperdir=./upper,workdir=./work overlay ./merged

if [ "$?" != '0' ] ; then
    echo "Fail to mount overlayfs!"
    exit 1
fi


echo "环境创建成功!"
echo "即将进入测试环境，要退出环境，执行 poweroff 即可"
echo "    或连续按三次 'ctrl + ]' 强制退出环境"
echo "按任意键继续..."
read

sudo systemd-nspawn -D ./merged \
--bind=../opt/leigod/fake_os-release:/etc/os-release \
--bind=../opt/leigod/fake_product_name:/sys/class/dmi/id/product_name --boot


echo "测试环境退出，正在卸载 overlayfs..."
sudo umount ./merged
