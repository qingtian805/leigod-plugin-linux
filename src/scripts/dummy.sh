#!/bin/bash

FAKE_MAC="aa:a2:a9:e5:8d:fa"

setup_wlan0() {
    if ! ip link show wlan0 &> /dev/null; then
        ip link add wlan0 type dummy || {
            echo "Unable to create dummy wlan0; check dummy kernel support and CAP_NET_ADMIN"
            return 1
        }
    elif ! ip -d link show wlan0 2>/dev/null | grep -qw dummy; then
        echo "Existing wlan0 is a physical interface; its MAC is managed externally"
        echo "Disable NetworkManager MAC randomization before binding (see README)"
        return 0
    fi

    ip link set wlan0 down || return 1
    ip link set wlan0 address "$FAKE_MAC" || return 1
    ip link set wlan0 up || return 1
    echo "Stable dummy wlan0 ready with MAC $FAKE_MAC"
}

destory_wlan0() {
    if ip -d link show wlan0 2> /dev/null | grep -qw dummy; then
        ip link delete wlan0
        echo "Deleted dummy wlan0"
    else
        echo "Wlan0 is not dummy"
    fi
}

case $1 in
    start)
        setup_wlan0
        ;;
    stop)
        destory_wlan0
        ;;
    *)
        setup_wlan0
        ;;
esac
