# @summary Quieten the syslog: drop DHCP chatter and keep fastd logs in their own file.
#
# @param package_names
#   Packages providing rsyslog and logrotate.
class ffnord::rsyslog (
  Array[String[1]] $package_names,
) {
  package { $package_names:
    ensure => installed,
  }

  service { 'rsyslog':
    ensure  => running,
    enable  => true,
    require => Package[$package_names],
  }

  ['local0.conf', 'local7.conf', 'dhcp.conf', 'fastd.conf'].each |String $conf| {
    file { "/etc/rsyslog.d/${conf}":
      ensure  => file,
      owner   => 'root',
      group   => 'root',
      mode    => '0644',
      source  => "puppet:///modules/ffnord/etc/rsyslog.d/${conf}",
      require => Package[$package_names],
      notify  => Service['rsyslog'],
    }
  }

  file { '/var/log/fastd':
    ensure => directory,
    owner  => 'root',
    group  => 'root',
    mode   => '0755',
  }

  file { '/etc/logrotate.d/fastd':
    ensure  => file,
    owner   => 'root',
    group   => 'root',
    mode    => '0644',
    source  => 'puppet:///modules/ffnord/etc/logrotate.d/fastd',
    require => Package[$package_names],
  }
}
