# @summary Sort packets arriving on a device into a firewall zone.
#
# Creates `/etc/iptables.d/100-device-<title>` where the title is the
# device name.
#
# @param chain
#   Zone the device belongs to.
define ffnord::firewall::device (
  Ffnord::Firewall::Chain $chain = 'mesh',
) {
  file { "/etc/iptables.d/100-device-${title}":
    ensure  => file,
    owner   => 'root',
    group   => 'root',
    mode    => '0644',
    content => epp('ffnord/firewall/device.epp', {
      'device' => $title,
      'chain'  => $chain,
    }),
    require => File['/etc/iptables.d'],
  }
}
