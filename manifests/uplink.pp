# @summary IPv4 uplink via GRE tunnels and BGP.
#
# Mesh traffic is NATed to `nat_network` on a dummy interface and sent
# through one or more GRE tunnels (`ffnord::uplink::tunnel`) whose remote
# ends announce a default route via BGP into kernel table 42. Requires
# `ffnord::bird_ipv4_manage`. Mutually exclusive with `ffnord::vpn`. See
# https://wiki.freifunk.net/Freifunk_Hamburg/IPv4Uplink.
#
# @example
#   class { 'ffnord::uplink':
#     nat_network    => '198.51.100.8/29',
#     tunnel_network => '192.0.2.0/24',
#     tunnels        => {
#       'hamburg1' => {
#         local_public_ip  => '203.0.113.5',
#         remote_public_ip => '203.0.113.99',
#         local_ipv4       => '192.0.2.2/30',
#         remote_ip        => '192.0.2.1',
#         remote_as        => 65001,
#       },
#     },
#   }
#
# @param nat_network
#   Public IPv4 network the mesh traffic is masqueraded to; its first
#   address is configured on `dummy0`.
# @param tunnel_network
#   Network of the tunnel addresses, excluded from NAT.
# @param tunnels
#   GRE tunnels, keyed by name; the values are `ffnord::uplink::tunnel`
#   parameters.
class ffnord::uplink (
  Stdlib::IP::Address::V4::CIDR $nat_network,
  Stdlib::IP::Address::V4::CIDR $tunnel_network,
  Hash[String[1], Hash] $tunnels = {},
) {
  include ffnord

  unless $ffnord::bird_ipv4_manage {
    fail('ffnord::uplink requires ffnord::bird_ipv4_manage')
  }

  $nat = ffnord::cidr($nat_network)

  contain ffnord::checkgw

  file { '/etc/network/interfaces.d/dummy0':
    ensure  => file,
    owner   => 'root',
    group   => 'root',
    mode    => '0644',
    content => epp('ffnord/network/uplink-dummy.epp', {
      'nat_ip'      => $nat['address'],
      'nat_netmask' => $nat['netmask'],
    }),
    require => Class['ffnord::config'],
  }
  -> exec { 'ffnord-ifup-dummy0':
    command  => '/sbin/ifdown --force dummy0 >/dev/null 2>&1; /sbin/ifup dummy0',
    unless   => '/sbin/ifquery --state dummy0',
    provider => 'shell',
  }

  file { '/etc/iptables.d/910-Masquerade-uplink':
    ensure  => file,
    owner   => 'root',
    group   => 'root',
    mode    => '0644',
    content => "ip4tables -t nat -A POSTROUTING -o uplink-+ ! -d ${tunnel_network} -j SNAT --to ${nat['address']}\n",
    require => File['/etc/iptables.d'],
  }

  file { '/etc/iptables.d/910-Clamp-mss':
    ensure  => file,
    owner   => 'root',
    group   => 'root',
    mode    => '0644',
    content => "ip4tables -I FORWARD -p tcp --tcp-flags SYN,RST SYN -j TCPMSS --clamp-mss-to-pmtu\n",
    require => File['/etc/iptables.d'],
  }

  file { '/etc/bird/ffnord.d/10-uplink.conf':
    ensure  => file,
    owner   => 'root',
    group   => 'bird',
    mode    => '0640',
    content => epp('ffnord/bird/uplink.conf.epp', {
      'nat_network' => $nat_network,
      'icvpn_as'    => $ffnord::icvpn_as,
    }),
    require => File['/etc/bird/ffnord.d'],
    notify  => Service[$ffnord::bird::service_name],
  }

  $tunnels.each |String $name, Hash $params| {
    ffnord::uplink::tunnel { $name:
      * => $params,
    }
  }
}
