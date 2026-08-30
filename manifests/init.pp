# @summary Configure a host as a Freifunk (FFNord) mesh gateway.
#
# The main class installs the base packages, the shared configuration
# (`/etc/ffnord`, sysctl tuning, `/etc/network/interfaces.d`) and the
# firewall, then the services every mesh needs: ntp, batman-adv, fastd,
# isc-dhcp-server, radvd, bind9 and bird. Meshes themselves are declared
# with `ffnord::mesh`, either directly or through the `meshes` parameter.
#
# Optional features are separate public classes that can be declared in
# addition: `ffnord::icvpn`, `ffnord::vpn`, `ffnord::uplink`,
# `ffnord::alfred`, `ffnord::etckeeper`, `ffnord::mosh`,
# `ffnord::nullmailer`, `ffnord::rsyslog` and the `ffnord::monitor::*`
# agents.
#
# @example A gateway with one mesh, configured from Hiera
#   include ffnord
#
#   # data/nodes/gw0.example.net.yaml
#   ffnord::router_id: 10.35.0.1
#   ffnord::icvpn_as: 65035
#   ffnord::wan_devices:
#     - eth0
#   ffnord::meshes:
#     ffgc:
#       mesh_name: Freifunk Gotham City
#       mesh_as: 65035
#       mesh_mac: 'de:ad:be:ef:de:ad'
#       vpn_mac: 'de:ad:be:ff:de:ad'
#       range_ipv4: 10.35.0.0/16
#       mesh_ipv4: 10.35.0.1/19
#       mesh_ipv6: 'fd35:f308:a922::ff00/64'
#       fastd_peers_git: https://git.example.net/ffgc/peers.git
#       fastd_secret: '0000000000000000000000000000000000000000000000000000000000000000'
#       fastd_port: 11280
#       dhcp_ranges:
#         - 10.35.0.2 10.35.0.254
#
# @param router_id
#   Router identifier used by bird, usually the mesh IPv4 address of the
#   providing community.
# @param icvpn_as
#   Autonomous system number of the providing community. It is used for
#   the ICVPN sessions and as the local AS of the mesh peerings.
# @param wan_devices
#   Network devices that are placed in the `wan` firewall zone.
# @param meshes
#   Meshes to configure, keyed by mesh code. Every value is a hash of
#   `ffnord::mesh` parameters.
# @param bird_ipv4_manage
#   Whether IPv4 routing (kernel table 42, BGP peerings) is configured in
#   bird.
# @param bird_ipv6_manage
#   Whether IPv6 routing is configured in bird.
# @param gw_control_ips
#   Addresses `check-gateway` pings every minute to decide whether the
#   uplink is healthy. Only used together with `ffnord::vpn` or
#   `ffnord::uplink`.
# @param kernel_modules_manage
#   Load the kernel modules the gateway needs (nf_conntrack, batman-adv,
#   dummy) via `/etc/modules-load.d`. Disable on hosts that cannot load
#   modules, such as containers.
# @param maintenance
#   Bring the host up in maintenance mode: batman gateway mode is switched
#   off and DHCP/router advertisements are stopped. The state is kept in
#   `/var/lib/ffnord/maintenance` and toggled with the `maintenance`
#   command; this parameter only sets the initial state.
# @param conntrack_max
#   Value of `net.netfilter.nf_conntrack_max` and the conntrack hash size.
# @param conntrack_tcp_timeout
#   Established TCP conntrack timeout in seconds.
# @param conntrack_udp_timeout
#   UDP conntrack timeout in seconds.
# @param rmem_default
#   Default receive socket buffer size in bytes.
# @param rmem_max
#   Maximum receive socket buffer size in bytes.
# @param wmem_default
#   Default send socket buffer size in bytes.
# @param wmem_max
#   Maximum send socket buffer size in bytes.
# @param max_backlog
#   Number of packets queued on an interface when the kernel cannot keep
#   up (`net.core.netdev_max_backlog`).
class ffnord (
  Stdlib::IP::Address::V4::Nosubnet $router_id,
  Ffnord::As $icvpn_as,
  Array[String[1]] $wan_devices,
  Hash[Ffnord::Mesh_code, Hash] $meshes = {},
  Boolean $bird_ipv4_manage = true,
  Boolean $bird_ipv6_manage = true,
  Array[Stdlib::IP::Address::Nosubnet] $gw_control_ips = ['138.201.16.163'],
  Boolean $kernel_modules_manage = true,
  Boolean $maintenance = false,
  Integer[1] $conntrack_max = 32768,
  Integer[1] $conntrack_tcp_timeout = 1200,
  Integer[1] $conntrack_udp_timeout = 65,
  Integer[1] $rmem_default = 87380,
  Integer[1] $rmem_max = 12582912,
  Integer[1] $wmem_default = 87380,
  Integer[1] $wmem_max = 12582912,
  Integer[1] $max_backlog = 5000,
) {
  contain ffnord::install
  contain ffnord::config
  contain ffnord::firewall
  contain ffnord::ntp
  contain ffnord::batman_adv
  contain ffnord::fastd
  contain ffnord::dhcpd
  contain ffnord::radvd
  contain ffnord::named
  contain ffnord::meta

  Class['ffnord::install']
  -> Class['ffnord::config']
  -> Class['ffnord::firewall']
  -> Class[
    'ffnord::ntp',
    'ffnord::batman_adv',
    'ffnord::fastd',
    'ffnord::dhcpd',
    'ffnord::radvd',
    'ffnord::named',
  ]
  -> Class['ffnord::meta']

  if $bird_ipv4_manage or $bird_ipv6_manage {
    contain ffnord::bird
    Class['ffnord::firewall'] -> Class['ffnord::bird'] -> Class['ffnord::meta']
  }

  $meshes.each |Ffnord::Mesh_code $code, Hash $params| {
    ffnord::mesh { $code:
      * => $params,
    }
  }
}
