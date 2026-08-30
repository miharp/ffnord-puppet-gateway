# @summary A GRE tunnel to an IPv4 uplink provider with a BGP session on top.
#
# The title is the tunnel name; the interface is called `uplink-<title>`.
#
# @param local_public_ip
#   Public IPv4 address of this gateway.
# @param remote_public_ip
#   Public IPv4 address of the remote tunnel end.
# @param local_ipv4
#   Tunnel address of this gateway, CIDR notation.
# @param remote_ip
#   Tunnel address of the remote end.
# @param remote_as
#   AS number of the remote BGP speaker announcing the default route.
# @param tunnel_mtu
#   MTU of the tunnel interface.
define ffnord::uplink::tunnel (
  Stdlib::IP::Address::V4::Nosubnet $local_public_ip,
  Stdlib::IP::Address::V4::Nosubnet $remote_public_ip,
  Stdlib::IP::Address::V4::CIDR $local_ipv4,
  Stdlib::IP::Address::V4::Nosubnet $remote_ip,
  Ffnord::As $remote_as,
  Integer[576, 1500] $tunnel_mtu = 1426,
) {
  unless defined(Class['ffnord::uplink']) {
    fail('ffnord::uplink::tunnel requires the ffnord::uplink class to be declared first')
  }

  $local = ffnord::cidr($local_ipv4)

  file { "/etc/network/interfaces.d/uplink-${title}":
    ensure  => file,
    owner   => 'root',
    group   => 'root',
    mode    => '0644',
    content => epp('ffnord/network/uplink-gre.epp', {
      'name'             => $title,
      'local_ip'         => $local['address'],
      'local_netmask'    => $local['netmask'],
      'local_public_ip'  => $local_public_ip,
      'remote_public_ip' => $remote_public_ip,
      'tunnel_mtu'       => $tunnel_mtu,
    }),
    require => Class['ffnord::config'],
  }
  -> exec { "ffnord-ifup-uplink-${title}":
    command  => "/sbin/ifdown --force uplink-${title} >/dev/null 2>&1; /sbin/ifup uplink-${title}",
    unless   => "/sbin/ifquery --state uplink-${title}",
    provider => 'shell',
  }

  file { "/etc/bird/ffnord.d/20-uplink-${title}.conf":
    ensure  => file,
    owner   => 'root',
    group   => 'bird',
    mode    => '0640',
    content => epp('ffnord/bird/uplink-peer.conf.epp', {
      'name'      => $title,
      'local_ip'  => $local['address'],
      'remote_ip' => $remote_ip,
      'remote_as' => $remote_as,
    }),
    require => File['/etc/bird/ffnord.d/10-uplink.conf'],
    notify  => Service[$ffnord::bird::service_name],
  }

  ffnord::firewall::forward { "uplink-${title}":
    chain => 'mesh',
  }

  ffnord::firewall::service { "gre-${title}":
    protos => ['gre'],
    source => $remote_public_ip,
    chains => ['wan'],
  }
}
