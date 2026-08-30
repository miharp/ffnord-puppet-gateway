# @summary Let bind9 listen on and answer to a mesh.
#
# @param mesh_ipv4
#   IPv4 address of the gateway in the mesh, CIDR notation.
# @param mesh_ipv6
#   IPv6 address of the gateway in the mesh, CIDR notation.
#
# @api private
define ffnord::named::mesh (
  Stdlib::IP::Address::V4::CIDR $mesh_ipv4,
  Stdlib::IP::Address::V6::CIDR $mesh_ipv6,
) {
  assert_private()

  $v4 = ffnord::cidr($mesh_ipv4)
  $v6 = ffnord::cidr($mesh_ipv6)

  concat::fragment {
    default:
      target => '/etc/bind/named.conf.ffnord-acls',
    ;
    "ffnord-named-acl-listen4-${title}":
      order   => '11',
      content => "  ${v4['address']};\n",
    ;
    "ffnord-named-acl-listen6-${title}":
      order   => '21',
      content => "  ${v6['address']};\n",
    ;
    "ffnord-named-acl-query-${title}":
      order   => '31',
      content => "  ${v4['network']}/${v4['prefixlen']};\n  ${v6['network']}/${v6['prefixlen']};\n",
    ;
  }
}
