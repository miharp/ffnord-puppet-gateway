# @summary Run A.L.F.R.E.D. and batadv-vis on every mesh and announce the gateway.
#
# One `alfred@<mesh code>` and one `batadv-vis@<mesh code>` service is
# started per declared `ffnord::mesh`. Every minute
# [ffnord-alfred-announce](https://github.com/ffnord/ffnord-alfred-announce)
# publishes the gateway status.
#
# @example
#   class { 'ffnord::alfred':
#     master => true,
#   }
#
# @param package_name
#   Package providing alfred and batadv-vis.
# @param master
#   Run alfred in master mode.
# @param announce_revision
#   Git revision of ffnord-alfred-announce to check out.
class ffnord::alfred (
  String[1] $package_name,
  Boolean $master = false,
  String[1] $announce_revision = 'b31922fd53d2796b69ac4bd260ad837a200d0d5f',
) {
  include ffnord

  package { $package_name:
    ensure => installed,
  }

  $alfred_opts = $master ? {
    true    => '-m',
    default => '',
  }

  file { '/etc/default/ffnord-alfred':
    ensure  => file,
    owner   => 'root',
    group   => 'root',
    mode    => '0644',
    content => "# Managed by Puppet (ffnord)\nALFRED_OPTS=${alfred_opts}\n",
  }

  file { '/etc/systemd/system/alfred@.service':
    ensure => file,
    owner  => 'root',
    group  => 'root',
    mode   => '0644',
    source => 'puppet:///modules/ffnord/etc/systemd/alfred@.service',
  }

  file { '/etc/systemd/system/batadv-vis@.service':
    ensure => file,
    owner  => 'root',
    group  => 'root',
    mode   => '0644',
    source => 'puppet:///modules/ffnord/etc/systemd/batadv-vis@.service',
  }

  exec { 'ffnord-alfred-daemon-reload':
    command     => '/usr/bin/systemctl daemon-reload',
    refreshonly => true,
    subscribe   => File['/etc/systemd/system/alfred@.service', '/etc/systemd/system/batadv-vis@.service'],
  }

  Ffnord::Alfred::Instance <| |>

  vcsrepo { '/opt/alfred-announce':
    ensure   => present,
    provider => git,
    source   => 'https://github.com/ffnord/ffnord-alfred-announce.git',
    revision => $announce_revision,
    require  => Class['ffnord::install'],
  }

  file { '/usr/local/bin/alfred-announce':
    ensure => file,
    owner  => 'root',
    group  => 'root',
    mode   => '0755',
    source => 'puppet:///modules/ffnord/usr/local/bin/alfred-announce',
  }

  cron { 'alfred-announce':
    command => '/usr/local/bin/alfred-announce',
    user    => 'root',
    minute  => '*',
    require => [Vcsrepo['/opt/alfred-announce'], File['/usr/local/bin/alfred-announce']],
  }

  ffnord::firewall::service { 'alfred':
    protos => ['udp'],
    chains => ['mesh', 'bat'],
    ports  => [16962],
  }
}
