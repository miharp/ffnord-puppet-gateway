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
