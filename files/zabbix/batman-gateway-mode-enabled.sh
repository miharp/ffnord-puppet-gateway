#!/bin/sh
/usr/sbin/batctl meshif "bat-$1" gw_mode | grep -c server
