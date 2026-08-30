# @summary Router advertisements for the mesh networks.
#
# `ffnord::radvd::interface` adds one section per mesh bridge. While the
# host is in maintenance mode the service is kept stopped.
#
# @param package_name
#   Package providing radvd.
# @param service_name
#   Service name of radvd.
#
# @api private
class ffnord::radvd (
  String[1] $package_name,
  String[1] $service_name,
) {
  assert_private()

  $service_ensure = $facts['ffnord_maintenance'] ? {
    true    => 'stopped',
    default => 'running',
  }

  package { $package_name:
    ensure => installed,
  }

  concat { '/etc/radvd.conf':
    ensure  => present,
    owner   => 'root',
    group   => 'root',
    mode    => '0644',
    require => Package[$package_name],
    notify  => Service[$service_name],
  }

  concat::fragment { 'ffnord-radvd-header':
    target  => '/etc/radvd.conf',
    order   => '01',
    content => "# Managed by Puppet (ffnord)\n",
  }

  service { $service_name:
    ensure  => $service_ensure,
    enable  => true,
    require => Package[$package_name],
  }

  @ffnord::monitor::nrpe::check_command { 'radvd':
    command => 'check_procs -w 2:2 -c 2:2 -C radvd',
  }
}
