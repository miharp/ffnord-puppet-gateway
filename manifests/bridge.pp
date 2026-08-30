# @summary Create the mesh bridge `br-<mesh code>` carrying the gateway addresses.
#
# Traffic entering the bridge is routed via kernel table 42 and dropped
# if that table has no route (policy rules 31000/31001).
#
# @param mesh_name
#   Human readable name of the community.
# @param mesh_ipv4
#   IPv4 address of the gateway in the mesh, CIDR notation.
# @param mesh_ipv6
#   IPv6 address of the gateway in the mesh, CIDR notation.
#
# @api private
define ffnord::bridge (
  String[1] $mesh_name,
  Stdlib::IP::Address::V4::CIDR $mesh_ipv4,
  Stdlib::IP::Address::V6::CIDR $mesh_ipv6,
) {
  assert_private()

  $v4 = ffnord::cidr($mesh_ipv4)
  $v6 = ffnord::cidr($mesh_ipv6)

  file { "/etc/network/interfaces.d/${title}-bridge":
    ensure  => file,
    owner   => 'root',
    group   => 'root',
    mode    => '0644',
    content => epp('ffnord/network/bridge.epp', {
      'mesh_code'      => $title,
      'mesh_name'      => $mesh_name,
      'ipv4_address'   => $v4['address'],
      'ipv4_netmask'   => $v4['netmask'],
      'ipv4_network'   => $v4['network'],
      'ipv4_prefixlen' => $v4['prefixlen'],
      'ipv6_address'   => $v6['address'],
      'ipv6_network'   => $v6['network'],
      'ipv6_prefixlen' => $v6['prefixlen'],
    }),
    require => Class['ffnord::config'],
  }
  # A failed ifup leaves addresses behind that make the next ifup fail, so
  # tear the interface down first; ifupdown only records a complete ifup.
  -> exec { "ffnord-ifup-br-${title}":
    command  => "/sbin/ifdown --force br-${title} >/dev/null 2>&1; /sbin/ifup br-${title}",
    unless   => "/sbin/ifquery --state br-${title}",
    provider => 'shell',
  }

  ffnord::monitor::vnstat::device { "br-${title}":
    require => Exec["ffnord-ifup-br-${title}"],
  }

  ffnord::firewall::device { "br-${title}":
    chain => 'mesh',
  }

  ffnord::firewall::forward { "br-${title}":
    chain => 'mesh',
  }
}
