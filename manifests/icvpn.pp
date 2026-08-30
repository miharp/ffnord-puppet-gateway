# @summary Connect the gateway to the Inter City VPN.
#
# Sets up the tinc network `icvpn` from the
# [icvpn](https://github.com/freifunk/icvpn) repository and BGP sessions
# with the other communities generated from icvpn-meta. Requires at least
# one of `ffnord::bird_ipv4_manage`/`ffnord::bird_ipv6_manage`.
#
# @example
#   class { 'ffnord::icvpn':
#     tinc_name        => 'gothamcity1',
#     tinc_private_key => Sensitive(lookup('icvpn_key')),
#     ipv4_address     => '10.207.0.1',
#     ipv6_address     => 'fec0::a:cf:0:35',
#     exclude_peerings => ['gothamcity'],
#   }
#
# @param tinc_name
#   Name of this host in the icvpn repository.
# @param tinc_private_key
#   RSA private key of this host (PEM).
# @param ipv4_address
#   Address of this host in the ICVPN IPv4 transfer network (10.207.0.0/16).
# @param ipv6_address
#   Address of this host in the ICVPN IPv6 transfer network (fec0::a:cf:0:0/96).
# @param icvpn_as
#   AS number announced to the ICVPN peers. Defaults to `ffnord::icvpn_as`.
# @param exclude_peerings
#   Communities from icvpn-meta not to peer with, usually the own one.
class ffnord::icvpn (
  String[1] $tinc_name,
  Ffnord::Secret $tinc_private_key,
  Stdlib::IP::Address::V4::Nosubnet $ipv4_address,
  Stdlib::IP::Address::V6::Nosubnet $ipv6_address,
  Optional[Ffnord::As] $icvpn_as = undef,
  Array[String[1]] $exclude_peerings = [],
) {
  include ffnord

  unless $ffnord::bird_ipv4_manage or $ffnord::bird_ipv6_manage {
    fail('ffnord::icvpn needs bird: enable ffnord::bird_ipv4_manage or ffnord::bird_ipv6_manage')
  }

  $as = pick($icvpn_as, $ffnord::icvpn_as)

  class { 'ffnord::tinc':
    tinc_name    => $tinc_name,
    private_key  => $tinc_private_key,
    ipv4_address => $ipv4_address,
    ipv6_address => $ipv6_address,
  }
  contain ffnord::tinc

  class { 'ffnord::bird::icvpn':
    icvpn_as     => $as,
    ipv4_address => $ipv4_address,
    ipv6_address => $ipv6_address,
  }
  contain ffnord::bird::icvpn

  Class['ffnord::firewall'] -> Class['ffnord::tinc'] -> Class['ffnord::bird::icvpn'] -> Class['ffnord::meta']

  ffnord::config::field { 'ICVPN':
    value => '1',
  }

  ffnord::config::field { 'ICVPN_EXCLUDE':
    value => $exclude_peerings,
  }
}
