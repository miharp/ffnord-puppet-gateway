# @summary Nagios NRPE agent with checks for every managed service.
#
# The feature classes declare their checks virtually with
# `ffnord::monitor::nrpe::check_command`; they are only realized when
# this class is declared.
#
# @example
#   class { 'ffnord::monitor::nrpe':
#     allowed_hosts => ['10.35.31.1'],
#   }
#
# @param allowed_hosts
#   Monitoring servers allowed to query the agent.
# @param package_names
#   Packages providing the agent and cron-apt (for `check_apt`).
# @param plugin_package_name
#   Package providing the Nagios plugins.
# @param service_name
#   Service name of the agent.
# @param plugin_dir
#   Directory of the Nagios plugins.
class ffnord::monitor::nrpe (
  Array[Stdlib::IP::Address::Nosubnet, 1] $allowed_hosts,
  Array[String[1]] $package_names,
  String[1] $plugin_package_name,
  String[1] $service_name,
  Stdlib::Absolutepath $plugin_dir,
) {
  include ffnord

  package { $package_names + [$plugin_package_name]:
    ensure => installed,
  }

  file { '/etc/nagios/nrpe.d/allowed_hosts.cfg':
    ensure  => file,
    owner   => 'root',
    group   => 'root',
    mode    => '0644',
    content => "allowed_hosts=${(['127.0.0.1'] + $allowed_hosts).join(',')}\n",
    require => Package[$package_names],
    notify  => Service[$service_name],
  }

  ffnord::monitor::nrpe::check_command { 'apt':
    command => 'check_apt -t 30',
  }

  Ffnord::Monitor::Nrpe::Check_command <| |>

  service { $service_name:
    ensure  => running,
    enable  => true,
    require => Package[$package_names],
  }

  ffnord::firewall::service { 'nrpe':
    ports  => [5666],
    chains => ['wan'],
  }
}
