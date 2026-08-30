# @summary Anonymised IPv4 uplink through an OpenVPN provider.
#
# Mesh traffic is masqueraded and sent through `tun-anonvpn`; the default
# route learned from the provider only lands in kernel table 42, so the
# host itself keeps its normal uplink. `check-gateway` watches the tunnel
# and disables the batman gateway mode when it fails. Mutually exclusive
# with `ffnord::uplink`.
#
# @example hide.io
#   class { 'ffnord::vpn':
#     provider => 'hideio',
#     server   => 'nl-7.hide.io',
#     port     => 3478,
#     user     => 'wayne',
#     password => Sensitive('brucessecretpw'),
#   }
#
# @example Any other provider
#   class { 'ffnord::vpn':
#     provider      => 'generic',
#     config_source => 'puppet:///modules/profile/anonvpn',
#     config_name   => 'provider.conf',
#   }
#
# @param provider
#   `hideio` and `pia` render a client configuration from the parameters
#   below; `generic` copies `config_source`.
# @param package_name
#   Package providing OpenVPN.
# @param server
#   Server to connect to (`hideio`, `pia`).
# @param port
#   Port of the server (`hideio`, `pia`).
# @param user
#   Account name (`hideio`, `pia`).
# @param password
#   Account password (`hideio`, `pia`).
# @param config_source
#   Directory with the client configuration, keys and certificates,
#   copied to `/etc/openvpn/generic` (`generic`). The configuration must
#   create `tun-anonvpn`, contain `script-security 2`, `route-noexec`
#   and `up anonvpn-up.sh`.
# @param config_name
#   Name of the configuration file inside `config_source` (`generic`).
class ffnord::vpn (
  Enum['hideio', 'pia', 'generic'] $provider,
  String[1] $package_name,
  Optional[Stdlib::Host] $server = undef,
  Optional[Stdlib::Port] $port = undef,
  Optional[String[1]] $user = undef,
  Optional[Ffnord::Secret] $password = undef,
  Optional[String[1]] $config_source = undef,
  String[1] $config_name = 'anonvpn.conf',
) {
  include ffnord

  if $provider == 'generic' {
    unless $config_source {
      fail("ffnord::vpn: provider 'generic' requires config_source")
    }
  } elsif [$server, $port, $user, $password].any |$value| { $value =~ Undef } {
    fail("ffnord::vpn: provider '${provider}' requires server, port, user and password")
  }

  package { $package_name:
    ensure => installed,
  }

  class { 'ffnord::checkgw':
    gw_interface => 'tun-anonvpn',
    gw_service   => 'openvpn@anonvpn',
  }
  contain ffnord::checkgw

  file { '/etc/openvpn/anonvpn-up.sh':
    ensure  => file,
    owner   => 'root',
    group   => 'root',
    mode    => '0755',
    source  => 'puppet:///modules/ffnord/etc/openvpn/anonvpn-up.sh',
    require => Package[$package_name],
  }

  $provider_dir = "/etc/openvpn/${provider}"

  file { $provider_dir:
    ensure  => directory,
    owner   => 'root',
    group   => 'root',
    mode    => '0755',
    require => Package[$package_name],
  }

  case $provider {
    'generic': {
      file { "${provider_dir}/config":
        ensure  => directory,
        owner   => 'root',
        group   => 'root',
        mode    => '0640',
        source  => $config_source,
        recurse => true,
        purge   => true,
        notify  => Service['openvpn@anonvpn'],
      }
      $config_file = "${provider_dir}/config/${config_name}"
    }
    default: {
      $secret = $password ? {
        Sensitive => $password.unwrap,
        default   => $password,
      }

      file { "${provider_dir}/${provider}.conf":
        ensure  => file,
        owner   => 'root',
        group   => 'root',
        mode    => '0644',
        content => epp("ffnord/openvpn/${provider}.conf.epp", {
          'server' => $server,
          'port'   => $port,
        }),
        notify  => Service['openvpn@anonvpn'],
      }

      file { "${provider_dir}/password":
        ensure    => file,
        owner     => 'root',
        group     => 'root',
        mode      => '0600',
        show_diff => false,
        content   => Sensitive("${user}\n${secret}\n"),
        notify    => Service['openvpn@anonvpn'],
      }

      $certificates = $provider ? {
        'hideio' => { 'TrustedRoot.pem' => 'hideio.root.pem' },
        'pia'    => { 'ca.rsa.2048.crt' => 'ca.rsa.2048.crt', 'crl.rsa.2048.pem' => 'crl.rsa.2048.pem' },
      }

      $certificates.each |String $target, String $src| {
        file { "${provider_dir}/${target}":
          ensure => file,
          owner  => 'root',
          group  => 'root',
          mode   => '0644',
          source => "puppet:///modules/ffnord/etc/openvpn/${src}",
          notify => Service['openvpn@anonvpn'],
        }
      }
      $config_file = "${provider_dir}/${provider}.conf"
    }
  }

  file { '/etc/openvpn/anonvpn.conf':
    ensure  => link,
    target  => $config_file,
    require => File['/etc/openvpn/anonvpn-up.sh'],
    notify  => Service['openvpn@anonvpn'],
  }

  service { 'openvpn@anonvpn':
    ensure  => running,
    enable  => true,
    require => Package[$package_name],
  }

  file { '/etc/iptables.d/910-Masquerade-tun-anonvpn':
    ensure  => file,
    owner   => 'root',
    group   => 'root',
    mode    => '0644',
    content => "ip4tables -t nat -A POSTROUTING -o tun-anonvpn -j MASQUERADE\n",
    require => File['/etc/iptables.d'],
  }

  ffnord::firewall::forward { 'tun-anonvpn':
    chain => 'mesh',
  }

  ffnord::monitor::vnstat::device { 'tun-anonvpn': }

  @ffnord::monitor::nrpe::check_command { 'openvpn_anonvpn':
    command => 'check_procs -c 1:1 -w 1:1 -C openvpn -a anonvpn',
  }
}
