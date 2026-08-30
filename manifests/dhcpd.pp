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
# @param defaults_path
#   File with the interfaces the DHCP server listens on. Only the IPv4
#   server is started, on the mesh bridges with a pool.
# @param default_lease_time
#   Default lease time in seconds.
# @param max_lease_time
#   Maximum lease time in seconds.
#
# @api private
class ffnord::dhcpd (
  String[1] $package_name,
  String[1] $service_name,
  Stdlib::Absolutepath $defaults_path,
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

  # Debian starts a DHCPv6 server as well unless INTERFACESv4 is set, and
  # that one fails without a subnet6. ffnord::dhcpd::subnet adds the
  # bridges.
  concat { $defaults_path:
    ensure         => present,
    owner          => 'root',
    group          => 'root',
    mode           => '0644',
    ensure_newline => false,
    require        => Package[$package_name],
    notify         => Service[$service_name],
  }

  concat::fragment { 'ffnord-dhcpd-defaults-header':
    target  => $defaults_path,
    order   => '00',
    content => "# Managed by Puppet (ffnord)\n# Only the IPv4 server runs, on the mesh bridges with a DHCP pool.\nINTERFACESv4=\"",
  }

  concat::fragment { 'ffnord-dhcpd-defaults-footer':
    target  => $defaults_path,
    order   => '99',
    content => "\"\nINTERFACESv6=\"\"\n",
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
