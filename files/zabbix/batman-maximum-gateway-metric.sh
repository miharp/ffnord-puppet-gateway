#!/bin/bash
# Longest batman-adv path to any visible gateway of mesh $1, 99 if one is unreachable.

metric=0
for gateway in $(/usr/sbin/batctl meshif "bat-$1" gwl | awk 'NR > 1 { print $1 }'); do
  traceroute=$(/usr/sbin/batctl meshif "bat-$1" traceroute "$gateway" | awk 'NR > 1')
  if [[ $traceroute =~ Unreachable ]]; then
    echo 99
    exit 0
  fi
  hops=$(wc -l <<< "$traceroute")
  if [[ $hops -gt $metric ]]; then
    metric=$hops
  fi
done
echo "$metric"
