# @summary Allow the clients of a mesh to query the NTP daemon.
#
# @param ipv4_net
#   IPv4 network of the mesh in CIDR notation.
# @param ipv6_net
#   IPv6 network of the mesh in CIDR notation.
#
# @api private
define ffnord::ntp::allow (
  Stdlib::IP::Address::V4::CIDR $ipv4_net,
  Stdlib::IP::Address::V6::CIDR $ipv6_net,
) {
  assert_private()

  $v4 = ffnord::cidr($ipv4_net)
  $v6 = ffnord::cidr($ipv6_net)

  concat::fragment { "ffnord-ntp-allow-${title}":
    target  => $ffnord::ntp::config_path,
    order   => '10',
    content => @("CONF"),
      # Mesh ${title}
      restrict ${v4['network']} mask ${v4['netmask']} nomodify notrap nopeer
      restrict -6 ${v6['network']} mask ${v6['netmask']} nomodify notrap nopeer
      | CONF
  }
}
