# @summary Accept incoming traffic for a service on the given zones.
#
# Creates `/etc/iptables.d/500-Allow-<title>`. Without `ports` the whole
# protocol is accepted, which is what `gre` needs.
#
# @example Accept fastd on the WAN zone
#   ffnord::firewall::service { 'fastd-ffgc':
#     ports  => [11280],
#     protos => ['udp'],
#     chains => ['wan'],
#   }
#
# @param protos
#   Protocols to accept.
# @param chains
#   Zones on which the service is reachable.
# @param ports
#   Destination ports, single ports or `from-to` ranges.
# @param source
#   Restrict the rule to this source address or network.
# @param rate_limit
#   Rate limit new connections with the `recent` match.
# @param rate_limit_seconds
#   Window in seconds for the rate limit.
# @param rate_limit_hitcount
#   Number of hits inside the window before packets are dropped.
define ffnord::firewall::service (
  Array[Ffnord::Firewall::Proto] $protos = ['tcp'],
  Array[Ffnord::Firewall::Chain] $chains = ['mesh'],
  Array[Ffnord::Port_range] $ports = [],
  Optional[Stdlib::IP::Address] $source = undef,
  Boolean $rate_limit = false,
  Integer[1] $rate_limit_seconds = 60,
  Integer[1] $rate_limit_hitcount = 10,
) {
  file { "/etc/iptables.d/500-Allow-${title}":
    ensure  => file,
    owner   => 'root',
    group   => 'root',
    mode    => '0644',
    content => epp('ffnord/firewall/service.epp', {
      'name'                => $title,
      'protos'              => $protos,
      'chains'              => $chains,
      'ports'               => $ports,
      'source'              => $source,
      'rate_limit'          => $rate_limit,
      'rate_limit_seconds'  => $rate_limit_seconds,
      'rate_limit_hitcount' => $rate_limit_hitcount,
    }),
    require => File['/etc/iptables.d'],
  }
}
