# @summary BGP routing with bird 2.
#
# The base configuration defines the `mesh4`/`mesh6` tables that are
# exported to kernel table 42 and the main table, and the templates for
# local peerings. Everything mesh, ICVPN or uplink specific is dropped
# into `/etc/bird/ffnord.d` by `ffnord::bird::mesh`, `ffnord::bird::icvpn`
# and `ffnord::uplink`. The files are included in alphabetical order, so
# they carry a numeric prefix: templates (`10-`) before the protocols
# that use them (`20-`).
#
# @param package_name
#   Package providing bird 2.
# @param service_name
#   Service name of bird.
#
# @api private
class ffnord::bird (
  String[1] $package_name,
  String[1] $service_name,
) {
  assert_private()

  package { $package_name:
    ensure => installed,
  }

  file { '/etc/bird/ffnord.d':
    ensure  => directory,
    owner   => 'root',
    group   => 'bird',
    mode    => '0755',
    recurse => true,
    purge   => true,
    ignore  => '*icvpn-peers*',
    require => Package[$package_name],
    notify  => Service[$service_name],
  }

  file { '/etc/bird/bird.conf':
    ensure  => file,
    owner   => 'root',
    group   => 'bird',
    mode    => '0640',
    content => epp('ffnord/bird/bird.conf.epp', {
      'router_id' => $ffnord::router_id,
      'ipv4'      => $ffnord::bird_ipv4_manage,
      'ipv6'      => $ffnord::bird_ipv6_manage,
    }),
    require => Package[$package_name],
    notify  => Service[$service_name],
  }

  service { $service_name:
    ensure  => running,
    enable  => true,
    restart => '/usr/sbin/birdc configure',
    require => Package[$package_name],
  }

  ffnord::firewall::service { 'bird':
    ports  => [179],
    protos => ['tcp'],
    chains => ['mesh'],
  }

  @ffnord::monitor::nrpe::check_command { 'bird':
    command => 'check_procs -w 1:1 -c 1:1 -C bird',
  }
}
