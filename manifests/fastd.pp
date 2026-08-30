# @summary Install fastd and the helpers shared by all instances.
#
# @param package_name
#   Package providing fastd.
#
# @api private
class ffnord::fastd (
  String[1] $package_name,
) {
  assert_private()

  package { $package_name:
    ensure => installed,
  }

  file { '/etc/fastd':
    ensure  => directory,
    owner   => 'root',
    group   => 'root',
    mode    => '0755',
    require => Package[$package_name],
  }

  # Debian's unit expands the instance with %I, which turns the dash in
  # "<name>-mvpn" into a slash. Use the literal instance name instead.
  file { '/etc/systemd/system/fastd@.service.d':
    ensure  => directory,
    owner   => 'root',
    group   => 'root',
    mode    => '0755',
    require => Package[$package_name],
  }

  file { '/etc/systemd/system/fastd@.service.d/ffnord.conf':
    ensure  => file,
    owner   => 'root',
    group   => 'root',
    mode    => '0644',
    content => "# Managed by Puppet (ffnord)\n[Service]\nExecStart=\nExecStart=/usr/bin/fastd --syslog-level info --syslog-ident fastd@%i -c /etc/fastd/%i/fastd.conf\n",
  }
  ~> exec { 'ffnord-fastd-daemon-reload':
    command     => '/usr/bin/systemctl daemon-reload',
    refreshonly => true,
  }

  file {
    default:
      ensure  => file,
      owner   => 'root',
      group   => 'root',
      mode    => '0755',
      require => Class['ffnord::install'],
    ;
    '/usr/local/bin/fastd-query':
      source => 'puppet:///modules/ffnord/usr/local/bin/fastd-query',
    ;
    '/usr/local/bin/update-fastd-keys':
      source => 'puppet:///modules/ffnord/usr/local/bin/update-fastd-keys',
    ;
  }

  cron { 'update-fastd-keys':
    command => '/usr/local/bin/update-fastd-keys pull',
    user    => 'root',
    minute  => '*/5',
    require => File['/usr/local/bin/update-fastd-keys'],
  }
}
