# @summary The tinc daemon of the ICVPN.
#
# @param tinc_name
#   Name of this host in the icvpn repository.
# @param private_key
#   RSA private key of this host (PEM).
# @param ipv4_address
#   Address of this host in the IPv4 transfer network.
# @param ipv6_address
#   Address of this host in the IPv6 transfer network.
# @param package_name
#   Package providing tinc.
#
# @api private
class ffnord::tinc (
  String[1] $tinc_name,
  Ffnord::Secret $private_key,
  Stdlib::IP::Address::V4::Nosubnet $ipv4_address,
  Stdlib::IP::Address::V6::Nosubnet $ipv6_address,
  String[1] $package_name,
) {
  assert_private()

  $key = $private_key ? {
    Sensitive => $private_key.unwrap,
    default   => $private_key,
  }

  package { $package_name:
    ensure => installed,
  }

  vcsrepo { '/etc/tinc/icvpn':
    ensure   => present,
    provider => git,
    source   => 'https://github.com/freifunk/icvpn.git',
    require  => Package[$package_name],
  }

  file { '/etc/tinc/icvpn/tinc.conf':
    ensure  => file,
    owner   => 'root',
    group   => 'root',
    mode    => '0644',
    content => epp('ffnord/tinc/tinc.conf.epp', { 'tinc_name' => $tinc_name }),
    require => Vcsrepo['/etc/tinc/icvpn'],
  }

  file { '/etc/tinc/icvpn/rsa_key.priv':
    ensure    => file,
    owner     => 'root',
    group     => 'root',
    mode      => '0600',
    show_diff => false,
    content   => Sensitive($key),
    require   => Vcsrepo['/etc/tinc/icvpn'],
  }

  file { '/etc/tinc/icvpn/tinc-up':
    ensure  => file,
    owner   => 'root',
    group   => 'root',
    mode    => '0755',
    content => epp('ffnord/tinc/tinc-up.epp', {
      'ipv4_address' => $ipv4_address,
      'ipv6_address' => $ipv6_address,
    }),
    require => Vcsrepo['/etc/tinc/icvpn'],
  }

  file { '/etc/tinc/icvpn/tinc-down':
    ensure  => file,
    owner   => 'root',
    group   => 'root',
    mode    => '0755',
    content => epp('ffnord/tinc/tinc-down.epp', {
      'ipv4_address' => $ipv4_address,
      'ipv6_address' => $ipv6_address,
    }),
    require => Vcsrepo['/etc/tinc/icvpn'],
  }

  # The repository ships a hook that regenerates ConnectTo statements.
  file { '/etc/tinc/icvpn/.git/hooks/post-merge':
    ensure  => link,
    target  => '/etc/tinc/icvpn/scripts/post-merge',
    require => Vcsrepo['/etc/tinc/icvpn'],
  }

  exec { 'ffnord-icvpn-post-merge':
    command => '/etc/tinc/icvpn/scripts/post-merge',
    cwd     => '/etc/tinc/icvpn',
    unless  => '/bin/grep -q ConnectTo /etc/tinc/icvpn/tinc.conf',
    require => File['/etc/tinc/icvpn/tinc.conf'],
  }

  service { 'tinc@icvpn':
    ensure    => running,
    enable    => true,
    require   => Exec['ffnord-icvpn-post-merge'],
    subscribe => File[
      '/etc/tinc/icvpn/tinc.conf',
      '/etc/tinc/icvpn/rsa_key.priv',
      '/etc/tinc/icvpn/tinc-up',
      '/etc/tinc/icvpn/tinc-down',
    ],
  }

  cron { 'update-icvpn':
    command => 'cd /etc/tinc/icvpn && git pull -q',
    user    => 'root',
    minute  => '0',
    hour    => '6',
    require => Vcsrepo['/etc/tinc/icvpn'],
  }

  ffnord::firewall::device { 'icvpn':
    chain => 'mesh',
  }

  ffnord::firewall::forward { 'icvpn':
    chain => 'mesh',
  }

  ffnord::firewall::service { 'tincd':
    ports  => [655],
    protos => ['tcp', 'udp'],
    chains => ['wan'],
  }

  @ffnord::etckeeper::ignore { '/etc/tinc/icvpn': }

  @ffnord::monitor::nrpe::check_command { 'tinc_icvpn':
    command => 'check_procs -c 1:1 -w 1:1 -C tincd -a "-n icvpn"',
  }
}
