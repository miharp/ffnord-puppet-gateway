# @summary Keep the ICVPN meta data and scripts up to date.
#
# The [icvpn-meta](https://github.com/freifunk/icvpn-meta) repository
# describes all Freifunk communities. `update-meta` renders the DNS
# forward zones for bind9 from it and, when `ffnord::icvpn` is declared,
# the ICVPN BGP peers for bird.
#
# @param icvpn_scripts_revision
#   Git revision of [icvpn-scripts](https://github.com/freifunk/icvpn-scripts)
#   to check out.
#
# @api private
class ffnord::meta (
  String[1] $icvpn_scripts_revision = 'e5bb5a6948a136453ae1cbe2b27a705f86526579',
) {
  assert_private()

  vcsrepo { '/var/lib/icvpn-meta':
    ensure   => present,
    provider => git,
    source   => 'https://github.com/freifunk/icvpn-meta.git',
  }

  vcsrepo { '/opt/icvpn-scripts':
    ensure   => present,
    provider => git,
    source   => 'https://github.com/freifunk/icvpn-scripts.git',
    revision => $icvpn_scripts_revision,
  }

  file { '/usr/local/bin/update-meta':
    ensure => file,
    owner  => 'root',
    group  => 'root',
    mode   => '0755',
    source => 'puppet:///modules/ffnord/usr/local/bin/update-meta',
  }

  file { '/var/lib/icvpn-meta/.git/hooks/post-merge':
    ensure  => file,
    owner   => 'root',
    group   => 'root',
    mode    => '0755',
    content => "#!/bin/sh\n/usr/local/bin/update-meta reload\n",
    require => Vcsrepo['/var/lib/icvpn-meta'],
  }

  exec { 'ffnord-update-meta':
    command     => '/usr/local/bin/update-meta reload',
    refreshonly => true,
    subscribe   => [
      Vcsrepo['/var/lib/icvpn-meta'],
      Vcsrepo['/opt/icvpn-scripts'],
      File['/usr/local/bin/update-meta'],
      Concat['/etc/ffnord'],
    ],
  }

  cron { 'update-icvpn-meta':
    command => '/usr/local/bin/update-meta pull',
    user    => 'root',
    minute  => '0',
    require => File['/usr/local/bin/update-meta'],
  }
}
