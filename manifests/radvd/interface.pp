# @summary Announce the IPv6 prefix of a mesh on its bridge.
#
# The title is the interface name. Advertisements carry a default
# lifetime of zero, so the gateway is never used as default router; the
# batman-adv gateway selection takes care of that.
#
# @param mesh_ipv6
#   IPv6 address of the gateway in the mesh, CIDR notation.
#
# @api private
define ffnord::radvd::interface (
  Stdlib::IP::Address::V6::CIDR $mesh_ipv6,
) {
  assert_private()

  $v6 = ffnord::cidr($mesh_ipv6)

  concat::fragment { "ffnord-radvd-${title}":
    target  => '/etc/radvd.conf',
    order   => '10',
    content => epp('ffnord/radvd/interface.conf.epp', {
      'interface' => $title,
      'address'   => $v6['address'],
      'prefix'    => $v6['network'],
      'prefixlen' => $v6['prefixlen'],
    }),
  }
}
