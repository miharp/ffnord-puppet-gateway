# @summary DHCP server for the mesh networks.
#
# The configuration is assembled from fragments: `ffnord::dhcpd::subnet`
# adds a pool per mesh, `ffnord::dhcpd::static` includes static leases
# from a git repository. While the host is in maintenance mode the
# service is kept stopped.
#
# @param package_name
#   Package providing the DHCP server.
# @param service_name
#   Service name of the DHCP server.
# @param default_lease_time
#   Default lease time in seconds.
# @param max_lease_time
#   Maximum lease time in seconds.
#
# @api private
class ffnord::dhcpd (
  String[1] $package_name,
  String[1] $service_name,
  Integer[1] $default_lease_time = 60,
  Integer[1] $max_lease_time = 300,
) {
  assert_private()

  $service_ensure = $facts['ffnord_maintenance'] ? {
    true    => 'stopped',
    default => 'running',
  }

  package { $package_name:
    ensure => installed,
  }

  concat { '/etc/dhcp/dhcpd.conf':
    ensure  => present,
    owner   => 'root',
    group   => 'root',
    mode    => '0644',
    require => Package[$package_name],
    notify  => Service[$service_name],
  }

  concat::fragment { 'ffnord-dhcpd-base':
    target  => '/etc/dhcp/dhcpd.conf',
    order   => '01',
    content => epp('ffnord/dhcp/dhcpd.conf.epp', {
      'default_lease_time' => $default_lease_time,
      'max_lease_time'     => $max_lease_time,
    }),
  }

  # One file per mesh, included from dhcpd.conf. dhcp-pool-usage reads
  # them to report the pool usage per mesh.
  file { '/etc/dhcp/ffnord.d':
    ensure  => directory,
    owner   => 'root',
    group   => 'root',
    mode    => '0755',
    recurse => true,
    purge   => true,
    require => Package[$package_name],
    notify  => Service[$service_name],
  }

  file { '/etc/dhcp/statics':
    ensure  => directory,
    owner   => 'root',
    group   => 'root',
    mode    => '0755',
    require => Package[$package_name],
  }

  file { '/usr/local/bin/update-statics':
    ensure  => file,
    owner   => 'root',
    group   => 'root',
    mode    => '0755',
    source  => 'puppet:///modules/ffnord/usr/local/bin/update-statics',
    require => Class['ffnord::config'],
  }

  cron { 'update-statics':
    command => '/usr/local/bin/update-statics pull',
    user    => 'root',
    minute  => [0, 30],
    require => File['/usr/local/bin/update-statics'],
  }

  service { $service_name:
    ensure  => $service_ensure,
    enable  => true,
    require => Package[$package_name],
  }

  ffnord::firewall::service { 'dhcpd':
    chains => ['mesh'],
    ports  => [67, 68],
    protos => ['udp'],
  }

  @ffnord::monitor::nrpe::check_command { 'dhcpd':
    command => 'check_procs -c 1:1 -w 1:1 -C dhcpd',
  }
}
