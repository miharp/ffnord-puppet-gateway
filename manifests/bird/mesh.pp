# @summary Routing table and local BGP peerings of a mesh.
#
# Every mesh gets its own tables `mesh_<code>4`/`mesh_<code>6` that are
# piped into the main mesh tables. The community prefixes are rejected
# locally so they are never accepted from a peer.
#
# @param mesh_as
#   AS number used for the local peerings.
# @param mesh_ipv4
#   IPv4 address of the gateway in the mesh, CIDR notation.
# @param mesh_ipv6
#   IPv6 address of the gateway in the mesh, CIDR notation.
# @param range_ipv4
#   IPv4 range of the whole community.
# @param mesh_peerings
#   Other gateways of the community to peer with.
#
# @api private
define ffnord::bird::mesh (
  Ffnord::As $mesh_as,
  Stdlib::IP::Address::V4::CIDR $mesh_ipv4,
  Stdlib::IP::Address::V6::CIDR $mesh_ipv6,
  Stdlib::IP::Address::V4::CIDR $range_ipv4,
  Hash[String[1], Ffnord::Peering] $mesh_peerings = {},
) {
  assert_private()

  $v4 = ffnord::cidr($mesh_ipv4)
  $v6 = ffnord::cidr($mesh_ipv6)

  file { "/etc/bird/ffnord.d/10-mesh-${title}.conf":
    ensure  => file,
    owner   => 'root',
    group   => 'bird',
    mode    => '0640',
    content => epp('ffnord/bird/mesh.conf.epp', {
      'mesh_code'      => $title,
      'ipv4'           => $ffnord::bird_ipv4_manage,
      'ipv6'           => $ffnord::bird_ipv6_manage,
      'mesh_as'        => $mesh_as,
      'ipv4_address'   => $v4['address'],
      'range_ipv4'     => $range_ipv4,
      'ipv6_address'   => $v6['address'],
      'ipv6_network'   => $v6['network'],
      'ipv6_prefixlen' => $v6['prefixlen'],
      'peerings'       => $mesh_peerings,
    }),
    require => File['/etc/bird/ffnord.d'],
    notify  => Service[$ffnord::bird::service_name],
  }
}
