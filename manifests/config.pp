# @summary Shared configuration: `/etc/ffnord`, helper scripts, sysctl tuning and the network base.
#
# @api private
class ffnord::config {
  assert_private()

  # /etc/ffnord is sourced by the helper scripts. Feature classes add
  # their settings with ffnord::config::field.
  concat { '/etc/ffnord':
    ensure         => present,
    owner          => 'root',
    group          => 'root',
    mode           => '0644',
    ensure_newline => true,
  }

  concat::fragment { 'ffnord-header':
    target  => '/etc/ffnord',
    order   => '00',
    content => "# Managed by Puppet (ffnord). Local changes will be overwritten.\n",
  }

  ffnord::config::field { 'INCLUDE_BIRD4':
    value => $ffnord::bird_ipv4_manage,
  }

  ffnord::config::field { 'INCLUDE_BIRD6':
    value => $ffnord::bird_ipv6_manage,
  }

  # Runtime state that must survive Puppet runs (maintenance mode).
  file { '/var/lib/ffnord':
    ensure => directory,
    owner  => 'root',
    group  => 'root',
    mode   => '0755',
  }

  if $ffnord::maintenance {
    file { '/var/lib/ffnord/maintenance':
      ensure  => file,
      owner   => 'root',
      group   => 'root',
      mode    => '0644',
      replace => false,
      content => "1\n",
    }
  }

  file {
    default:
      ensure => file,
      owner  => 'root',
      group  => 'root',
      mode   => '0755',
    ;
    '/usr/local/bin/maintenance':
      source => 'puppet:///modules/ffnord/usr/local/bin/maintenance',
    ;
    '/usr/local/bin/check-services':
      source => 'puppet:///modules/ffnord/usr/local/bin/check-services',
    ;
    # Also used by the maintenance command; ffnord::checkgw adds the cron job.
    '/usr/local/bin/check-gateway':
      source => 'puppet:///modules/ffnord/usr/local/bin/check-gateway',
    ;
    '/usr/local/include/ffnord-update.common':
      mode   => '0644',
      source => 'puppet:///modules/ffnord/usr/local/include/ffnord-update.common',
    ;
    # rc.local runs every file in /etc/rclocal.d, which build-firewall
    # uses to persist sysfs values.
    '/etc/rc.local':
      source => 'puppet:///modules/ffnord/etc/rc.local',
    ;
    '/etc/rclocal.d':
      ensure => directory,
    ;
  }

  # Interface definitions are dropped into /etc/network/interfaces.d and
  # all mesh routing happens in kernel table 42.
  file { '/etc/network/interfaces.d':
    ensure => directory,
    owner  => 'root',
    group  => 'root',
    mode   => '0755',
  }

  file_line { 'ffnord-interfaces-source':
    path    => '/etc/network/interfaces',
    line    => 'source /etc/network/interfaces.d/*',
    require => File['/etc/network/interfaces.d'],
  }

  file_line { 'ffnord-rt_tables-mesh':
    path => '/etc/iproute2/rt_tables',
    line => '42 mesh',
  }

  # Kernel modules: connection tracking (for the sysctls below), the
  # batman-adv mesh and dummy interfaces used to pin mesh MAC addresses.
  if $ffnord::kernel_modules_manage {
    file { '/etc/modules-load.d/ffnord.conf':
      ensure  => file,
      owner   => 'root',
      group   => 'root',
      mode    => '0644',
      content => "nf_conntrack\nbatman-adv\ndummy\n",
    }
    ~> exec { 'ffnord-modules-load':
      command     => '/usr/bin/systemctl restart systemd-modules-load.service',
      refreshonly => true,
      before      => File['/etc/sysctl.d/60-ffnord-conntrack.conf', '/etc/sysctl.d/60-ffnord-routing.conf'],
    }
  }

  # sysctl -e skips keys whose module is not loaded instead of failing.
  file { '/etc/sysctl.d/60-ffnord-conntrack.conf':
    ensure  => file,
    owner   => 'root',
    group   => 'root',
    mode    => '0644',
    content => "net.netfilter.nf_conntrack_max=${ffnord::conntrack_max}\n",
  }
  ~> exec { 'ffnord-sysctl-conntrack':
    command     => '/usr/sbin/sysctl -e -p /etc/sysctl.d/60-ffnord-conntrack.conf',
    refreshonly => true,
  }

  file { '/etc/sysctl.d/60-ffnord-routing.conf':
    ensure  => file,
    owner   => 'root',
    group   => 'root',
    mode    => '0644',
    content => epp('ffnord/sysctl/routing.conf.epp', {
      'conntrack_tcp_timeout' => $ffnord::conntrack_tcp_timeout,
      'conntrack_udp_timeout' => $ffnord::conntrack_udp_timeout,
      'rmem_default'          => $ffnord::rmem_default,
      'rmem_max'              => $ffnord::rmem_max,
      'wmem_default'          => $ffnord::wmem_default,
      'wmem_max'              => $ffnord::wmem_max,
      'max_backlog'           => $ffnord::max_backlog,
    }),
  }
  ~> exec { 'ffnord-sysctl-routing':
    command     => '/usr/sbin/sysctl -e -p /etc/sysctl.d/60-ffnord-routing.conf',
    refreshonly => true,
  }

  file { '/etc/sysctl.d/60-ffnord-panic.conf':
    ensure  => file,
    owner   => 'root',
    group   => 'root',
    mode    => '0644',
    content => "kernel.panic = 10\n",
  }
}
