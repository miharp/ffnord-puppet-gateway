# @summary Turn the host into a gateway for one community.
#
# Creates the bridge `br-<mesh code>`, the batman-adv interface, a fastd
# instance for the nodes, and configures DHCP, DNS, NTP, router
# advertisements and BGP peerings for the mesh. The title is the mesh
# code.
#
# @example
#   ffnord::mesh { 'ffgc':
#     mesh_name       => 'Freifunk Gotham City',
#     mesh_as         => 65035,
#     mesh_mac        => 'de:ad:be:ef:de:ad',
#     vpn_mac         => 'de:ad:be:ff:de:ad',
#     range_ipv4      => '10.35.0.0/16',
#     mesh_ipv4       => '10.35.0.1/19',
#     mesh_ipv6       => 'fd35:f308:a922::ff00/64',
#     mesh_peerings   => {
#       'gc-gw1' => { 'ipv4' => '10.35.5.1', 'ipv6' => 'fd35:f308:a922::ff01' },
#     },
#     fastd_peers_git => 'https://git.example.net/ffgc/peers.git',
#     fastd_secret    => Sensitive('...'),
#     fastd_port      => 11280,
#     dhcp_ranges     => ['10.35.0.2 10.35.0.254'],
#     dns_servers     => ['10.35.5.1'],
#   }
#
# @param mesh_name
#   Name of the community, e.g. `Freifunk Gotham City`.
# @param mesh_as
#   AS number of the community, used for the local peerings.
# @param mesh_mac
#   MAC address of the batman-adv interface.
# @param vpn_mac
#   MAC address of the fastd interface; must differ from `mesh_mac` and
#   be unique in the mesh.
# @param range_ipv4
#   IPv4 range allocated to the community, e.g. `10.35.0.0/16`.
# @param mesh_ipv4
#   IPv4 address of this gateway in the mesh, e.g. `10.35.0.1/19`. The
#   prefix is the network served by this gateway.
# @param mesh_ipv6
#   IPv6 address of this gateway in the mesh, e.g. `fd35:f308:a922::ff00/64`.
# @param fastd_peers_git
#   Git repository with the fastd public keys of the nodes.
# @param fastd_secret
#   Private fastd key of this gateway (64 hex characters).
# @param fastd_port
#   UDP port of the fastd instance.
# @param mesh_code
#   Code of the community, e.g. `ffgc`. Defaults to the title.
# @param mesh_peerings
#   Other gateways of the community, keyed by name, to exchange routes
#   with via iBGP.
# @param mesh_mtu
#   MTU of the fastd interface.
# @param fastd_verify
#   Command fastd runs to verify unknown peers, e.g. `true` to accept
#   every node.
# @param dhcp_ranges
#   DHCP pools handed out on the mesh as `first last`. Without ranges no
#   DHCP subnet is configured.
# @param dns_servers
#   Additional DNS servers of the community announced via DHCP.
# @param mesh_hop_penalty
#   batman-adv hop penalty of this gateway.
define ffnord::mesh (
  String[1] $mesh_name,
  Ffnord::As $mesh_as,
  Stdlib::MAC $mesh_mac,
  Stdlib::MAC $vpn_mac,
  Stdlib::IP::Address::V4::CIDR $range_ipv4,
  Stdlib::IP::Address::V4::CIDR $mesh_ipv4,
  Stdlib::IP::Address::V6::CIDR $mesh_ipv6,
  String[1] $fastd_peers_git,
  Ffnord::Secret $fastd_secret,
  Stdlib::Port $fastd_port,
  Ffnord::Mesh_code $mesh_code = $title,
  Hash[String[1], Ffnord::Peering] $mesh_peerings = {},
  Integer[1280, 1500] $mesh_mtu = 1280,
  Optional[String[1]] $fastd_verify = undef,
  Array[Ffnord::Dhcp_range] $dhcp_ranges = [],
  Array[Stdlib::IP::Address::V4::Nosubnet] $dns_servers = [],
  Integer[0, 255] $mesh_hop_penalty = 60,
) {
  unless defined(Class['ffnord']) {
    fail('ffnord::mesh requires the ffnord class to be declared first')
  }

  $v4 = ffnord::cidr($mesh_ipv4)

  ffnord::bridge { $mesh_code:
    mesh_name => $mesh_name,
    mesh_ipv4 => $mesh_ipv4,
    mesh_ipv6 => $mesh_ipv6,
  }

  # The services bind to the bridge addresses, so the bridge comes first.
  Ffnord::Bridge[$mesh_code] -> Class['ffnord::dhcpd', 'ffnord::radvd', 'ffnord::named']

  ffnord::batman_adv::interface { $mesh_code:
    mesh_mac         => $mesh_mac,
    mesh_hop_penalty => $mesh_hop_penalty,
    require          => Ffnord::Bridge[$mesh_code],
  }

  ffnord::fastd::instance { $mesh_code:
    mesh_code       => $mesh_code,
    vpn_mac         => $vpn_mac,
    mesh_mtu        => $mesh_mtu,
    fastd_secret    => $fastd_secret,
    fastd_port      => $fastd_port,
    fastd_peers_git => $fastd_peers_git,
    fastd_verify    => $fastd_verify,
  }

  ffnord::ntp::allow { $mesh_code:
    ipv4_net => $mesh_ipv4,
    ipv6_net => $mesh_ipv6,
  }

  ffnord::dhcpd::subnet { "br-${mesh_code}":
    mesh_code    => $mesh_code,
    ipv4_address => $v4['address'],
    ipv4_network => $v4['network'],
    ipv4_netmask => $v4['netmask'],
    ranges       => $dhcp_ranges,
    dns_servers  => $dns_servers,
  }

  ffnord::radvd::interface { "br-${mesh_code}":
    mesh_ipv6 => $mesh_ipv6,
  }

  ffnord::named::mesh { $mesh_code:
    mesh_ipv4 => $mesh_ipv4,
    mesh_ipv6 => $mesh_ipv6,
  }

  if $ffnord::bird_ipv4_manage or $ffnord::bird_ipv6_manage {
    ffnord::bird::mesh { $mesh_code:
      mesh_as       => $mesh_as,
      mesh_ipv4     => $mesh_ipv4,
      mesh_ipv6     => $mesh_ipv6,
      range_ipv4    => $range_ipv4,
      mesh_peerings => $mesh_peerings,
    }
  }

  @ffnord::alfred::instance { $mesh_code: }
}
