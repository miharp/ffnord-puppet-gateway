# @summary Zabbix agent with user parameters for the gateway services.
#
# The feature classes declare their checks virtually with
# `ffnord::monitor::zabbix::check_script`; they are only realized when
# this class is declared. The check scripts are installed to
# `/opt/bin/zabbix`.
#
# @example
#   class { 'ffnord::monitor::zabbix':
#     server => '10.35.31.1',
#   }
#
# @param server
#   Zabbix server (passive checks and active check source).
# @param package_name
#   Package providing the agent.
# @param service_name
#   Service name of the agent.
# @param config_dir
#   Directory for agent configuration drop-ins.
class ffnord::monitor::zabbix (
  Stdlib::IP::Address::Nosubnet $server,
  String[1] $package_name,
  String[1] $service_name,
  Stdlib::Absolutepath $config_dir,
) {
  include ffnord

  package { $package_name:
    ensure => installed,
  }

  file { "${config_dir}/gw_monitoring.conf":
    ensure  => file,
    owner   => 'root',
    group   => 'root',
    mode    => '0644',
    content => "# Managed by Puppet (ffnord)\nServer=${server}\nServerActive=${server}\nHostname=${facts['networking']['fqdn']}\n",
    require => Package[$package_name],
    notify  => Service[$service_name],
  }

  file { ['/opt/bin', '/opt/bin/zabbix']:
    ensure => directory,
    owner  => 'root',
    group  => 'root',
    mode   => '0755',
  }

  file { '/opt/bin/zabbix/scripts':
    ensure  => directory,
    owner   => 'root',
    group   => 'root',
    mode    => '0755',
    source  => 'puppet:///modules/ffnord/zabbix',
    recurse => true,
    purge   => true,
    require => File['/opt/bin/zabbix'],
  }

  file { '/etc/sudoers.d/20-zabbix-ffnord':
    ensure       => file,
    owner        => 'root',
    group        => 'root',
    mode         => '0440',
    content      => "zabbix ALL=(root) NOPASSWD: /opt/bin/zabbix/scripts/*\n",
    validate_cmd => '/usr/sbin/visudo -cf %',
    require      => Class['ffnord::install'],
  }

  Ffnord::Monitor::Zabbix::Check_script <| |>

  service { $service_name:
    ensure  => running,
    enable  => true,
    require => Package[$package_name],
  }

  ffnord::firewall::service { 'zabbix':
    ports  => [10050],
    source => $server,
    chains => ['wan'],
  }
}
