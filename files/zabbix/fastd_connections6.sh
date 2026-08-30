#!/bin/sh
export FASTD_SOCKET=/run/fastd-status.${2:-$1}-mvpn.sock
/usr/local/bin/fastd-query peers | grep '"address"' | grep -v any | grep '\[' | wc -l
