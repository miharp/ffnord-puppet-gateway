# @summary Time service for the mesh networks.
#
# Runs an NTP daemon that only answers clients from the configured meshes
# (see `ffnord::ntp::allow`).
#
# @param package_name
#   Package providing the NTP daemon.
# @param service_name
#   Service name of the NTP daemon.
# @param config_path
#   Path of the NTP configuration file.
# @param driftfile
#   Path of the drift file.
# @param statsdir
#   Directory for the statistics files.
# @param servers
#   Upstream time servers.
#
# @api private
class ffnord::ntp (
  String[1] $package_name,
  String[1] $service_name,
  Stdlib::Absolutepath $config_path,
  Stdlib::Absolutepath $driftfile,
  Stdlib::Absolutepath $statsdir,
  Array[Stdlib::Host] $servers = ['ptbtime1.ptb.de', 'ptbtime2.ptb.de', 'ptbtime3.ptb.de'],
) {
  assert_private()

  package { $package_name:
    ensure => installed,
  }

  concat { $config_path:
    ensure  => present,
    owner   => 'root',
    group   => 'root',
    mode    => '0644',
    require => Package[$package_name],
    notify  => Service[$service_name],
  }

  concat::fragment { 'ffnord-ntp-base':
    target  => $config_path,
    order   => '01',
    content => epp('ffnord/ntp/ntp.conf.epp', {
      'servers'   => $servers,
      'driftfile' => $driftfile,
      'statsdir'  => $statsdir,
    }),
  }

  service { $service_name:
    ensure  => running,
    enable  => true,
    require => Package[$package_name],
  }

  ffnord::firewall::service { 'ntpd':
    ports               => [123],
    protos              => ['udp'],
    chains              => ['mesh'],
    rate_limit          => true,
    rate_limit_seconds  => 3600,
    rate_limit_hitcount => 10,
  }
}
