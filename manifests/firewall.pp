# @summary Simple, file based iptables firewall.
#
# Rules are shell snippets in `/etc/iptables.d`, sourced in lexical order
# by `build-firewall`. The predefined rule set resets the tables, sets up
# connection tracking and sorts packets into the zone chains `mesh`,
# `wan` and `bat`, each with an `-input` and a `-forward` chain:
#
# * `000` reset
# * `050` preprocessing
# * `100` zone selection (`ffnord::firewall::device`)
# * `200` blocked ranges
# * `500` accepted services (`ffnord::firewall::service`)
# * `800` forwarding (`ffnord::firewall::forward`)
# * `900` drop the rest, NAT and mangle
#
# The rules are not applied by Puppet. Run `build-firewall` after a
# Puppet run to load and persist them.
#
# @param package_names
#   Packages providing iptables and the persistence service.
# @param service_name
#   Service that restores the saved rule set on boot.
# @param bcp38_manage
#   Drop packets with private, reserved or documentation source addresses
#   arriving on the WAN zone (BCP 38 ingress filtering). Disable when the
#   WAN devices are behind NAT or on a private network.
# @param ssh_rate_limit
#   Rate limit new SSH connections per source with the `recent` match.
# @param ssh_rate_limit_seconds
#   Window of the SSH rate limit in seconds.
# @param ssh_rate_limit_hitcount
#   New SSH connections allowed per source inside the window.
#
# @api private
class ffnord::firewall (
  Array[String[1]] $package_names,
  String[1] $service_name,
  Boolean $bcp38_manage = true,
  Boolean $ssh_rate_limit = true,
  Integer[1] $ssh_rate_limit_seconds = 60,
  Integer[1] $ssh_rate_limit_hitcount = 3,
) {
  assert_private()

  package { $package_names:
    ensure => installed,
  }

  service { $service_name:
    ensure  => running,
    enable  => true,
    require => Package[$package_names],
  }

  file { '/etc/iptables.d':
    ensure => directory,
    owner  => 'root',
    group  => 'root',
    mode   => '0755',
  }

  file { '/usr/local/bin/build-firewall':
    ensure => file,
    owner  => 'root',
    group  => 'root',
    mode   => '0755',
    source => 'puppet:///modules/ffnord/usr/local/bin/build-firewall',
  }

  $static_rules = [
    '000-RESET',
    '001-CHAINS',
    '050-FORWARD-PreProcessing',
    '050-INPUT-PreProcessing',
    '900-FORWARD-drop',
    '900-INPUT-drop',
    '900-LOG-drop',
  ]

  $static_rules.each |String $rule| {
    file { "/etc/iptables.d/${rule}":
      ensure  => file,
      owner   => 'root',
      group   => 'root',
      mode    => '0644',
      source  => "puppet:///modules/ffnord/etc/iptables.d/${rule}",
      require => File['/etc/iptables.d'],
    }
  }

  $bcp38_ensure = $bcp38_manage ? {
    true    => 'file',
    default => 'absent',
  }

  file { '/etc/iptables.d/200-block-bcp38':
    ensure  => $bcp38_ensure,
    owner   => 'root',
    group   => 'root',
    mode    => '0644',
    source  => 'puppet:///modules/ffnord/etc/iptables.d/200-block-bcp38',
    require => File['/etc/iptables.d'],
  }

  # Local block list, created once and never overwritten.
  file { '/etc/iptables.d/200-block-ranges':
    ensure  => file,
    owner   => 'root',
    group   => 'root',
    mode    => '0644',
    replace => false,
    source  => 'puppet:///modules/ffnord/etc/iptables.d/200-block-ranges',
    require => File['/etc/iptables.d'],
  }

  # Static rule of version 0.x, replaced by the generated one below; left
  # in place it would keep its rate limit.
  file { '/etc/iptables.d/500-Allow-SSH':
    ensure => absent,
  }

  ffnord::firewall::service { 'sshd':
    ports               => [22],
    protos              => ['tcp'],
    chains              => ['wan', 'mesh'],
    rate_limit          => $ssh_rate_limit,
    rate_limit_seconds  => $ssh_rate_limit_seconds,
    rate_limit_hitcount => $ssh_rate_limit_hitcount,
  }

  ffnord::firewall::device { $ffnord::wan_devices:
    chain => 'wan',
  }

  ffnord::firewall::set_value { 'conntrack_hashsize':
    path  => '/sys/module/nf_conntrack/parameters/hashsize',
    value => String($ffnord::conntrack_max),
  }

  @ffnord::monitor::zabbix::check_script { 'ip_conntrack_count':
    scriptname => 'ip_conntrack_count',
  }

  @ffnord::monitor::zabbix::check_script { 'ip_conntrack_max':
    scriptname => 'ip_conntrack_max',
  }
}
