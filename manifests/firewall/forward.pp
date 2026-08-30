# @summary Allow forwarding from a zone out of a device.
#
# Creates `/etc/iptables.d/800-<chain>-forward-ACCEPT-<title>` where the
# title is the outgoing device name.
#
# @param chain
#   Zone whose traffic may be forwarded to the device.
define ffnord::firewall::forward (
  Ffnord::Firewall::Chain $chain = 'mesh',
) {
  file { "/etc/iptables.d/800-${chain}-forward-ACCEPT-${title}":
    ensure  => file,
    owner   => 'root',
    group   => 'root',
    mode    => '0644',
    content => "# Forward packets from zone ${chain} to device ${title}\nip46tables -A ${chain}-forward -o ${title} -j ACCEPT\n",
    require => File['/etc/iptables.d'],
  }
}
