# @summary Munin node with traffic and UDP statistics plugins.
#
# @example
#   class { 'ffnord::monitor::munin':
#     allowed_server => '10.35.31.1',
#   }
#
# @param allowed_server
#   Munin server allowed to connect.
# @param package_name
#   Package providing munin-node.
# @param bind_address
#   Address the node listens on, `*` for all.
# @param interface
#   Interface whose traffic is graphed with vnstat.
class ffnord::monitor::munin (
  Stdlib::IP::Address::V4::Nosubnet $allowed_server,
  String[1] $package_name,
  String[1] $bind_address = '*',
  String[1] $interface = $facts['networking']['primary'],
) {
  include ffnord
  include ffnord::monitor::vnstat

  package { $package_name:
    ensure => installed,
  }

  ffnord::monitor::vnstat::device { $interface: }

  file { '/etc/munin/munin-node.conf':
    ensure  => file,
    owner   => 'root',
    group   => 'root',
    mode    => '0644',
    content => epp('ffnord/munin/munin-node.conf.epp', {
      'fqdn'           => $facts['networking']['fqdn'],
      'allowed_server' => $allowed_server,
      'bind_address'   => $bind_address,
    }),
    require => Package[$package_name],
    notify  => Service['munin-node'],
  }

  file {
    default:
      owner   => 'root',
      group   => 'root',
      require => Package[$package_name],
      notify  => Service['munin-node'],
    ;
    '/usr/share/munin/plugins/vnstat_':
      ensure => file,
      mode   => '0755',
      source => 'puppet:///modules/ffnord/usr/share/munin/plugins/vnstat_',
    ;
    "/etc/munin/plugins/vnstat_${interface}_monthly_rxtx":
      ensure => link,
      target => '/usr/share/munin/plugins/vnstat_',
    ;
    '/usr/share/munin/plugins/udp-statistics':
      ensure => file,
      mode   => '0755',
      source => 'puppet:///modules/ffnord/usr/share/munin/plugins/udp-statistics',
    ;
    '/etc/munin/plugins/udp-statistics':
      ensure => link,
      target => '/usr/share/munin/plugins/udp-statistics',
    ;
    '/etc/munin/plugin-conf.d/vnstat':
      ensure  => file,
      mode    => '0644',
      content => "[vnstat_${interface}_monthly_rxtx]\nenv.estimate 1\n",
    ;
  }

  service { 'munin-node':
    ensure  => running,
    enable  => true,
    require => Package[$package_name],
  }
}
