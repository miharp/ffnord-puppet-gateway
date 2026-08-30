#!/bin/sh
expr "$(/usr/sbin/batctl meshif "bat-$1" gwl | wc -l)" - 1
