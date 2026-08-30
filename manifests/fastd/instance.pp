# @summary A fastd instance that connects nodes to a mesh.
#
# `ffnord::mesh` declares one instance per mesh. Declare additional
# instances directly when a community needs more than one, for example a
# second port with a different MTU during a migration. The batman
# interface `bat-<mesh_code>` must belong to a declared `ffnord::mesh`.
#
# @example A second instance for mesh `ffgc`
#   ffnord::fastd::instance { 'ffgc-old':
#     mesh_code       => 'ffgc',
#     vpn_mac         => 'de:ad:be:fe:de:ad',
#     mesh_mtu        => 1426,
#     fastd_secret    => Sensitive('...'),
#     fastd_port      => 10000,
#     fastd_peers_git => 'https://git.example.net/ffgc/peers.git',
#   }
#
# @param mesh_code
#   Mesh this instance belongs to.
# @param vpn_mac
#   MAC address of the fastd interface, must be unique in the mesh.
# @param fastd_secret
#   Private key of this instance (64 hex characters). Generate one with
#   `fastd --generate-key`.
# @param fastd_port
#   UDP port fastd listens on.
# @param fastd_peers_git
#   Git repository with the public keys of the nodes.
# @param mesh_interface
#   Name of the instance; the interface is called `<mesh_interface>-mvpn`.
# @param mesh_mtu
#   MTU of the fastd interface. 1280 is safe for fastd over IPv4.
# @param fastd_verify
#   Command run to verify unknown peers, e.g. `true` to accept everybody.
# @param fastd_methods
#   Encryption methods offered to the peers, in order of preference.
# @param fastd_log_level
#   Syslog level of the instance.
define ffnord::fastd::instance (
  Ffnord::Mesh_code $mesh_code,
  Stdlib::MAC $vpn_mac,
  Ffnord::Secret $fastd_secret,
  Stdlib::Port $fastd_port,
  String[1] $fastd_peers_git,
  Ffnord::Interface $mesh_interface = $title,
  Integer[1280, 1500] $mesh_mtu = 1280,
  Optional[String[1]] $fastd_verify = undef,
  Array[String[1]] $fastd_methods = ['salsa2012+umac', 'salsa2012+gmac'],
  Enum['fatal', 'error', 'warn', 'info', 'verbose', 'debug'] $fastd_log_level = 'error',
) {
  unless defined(Class['ffnord']) {
    fail('ffnord::fastd::instance requires the ffnord class to be declared first')
  }

  $instance = "${mesh_interface}-mvpn"
  $config_dir = "/etc/fastd/${instance}"
  $secret = $fastd_secret ? {
    Sensitive => $fastd_secret.unwrap,
    default   => $fastd_secret,
  }

  file { $config_dir:
    ensure  => directory,
    owner   => 'root',
    group   => 'root',
    mode    => '0755',
    require => Class['ffnord::fastd'],
  }

  file { "${config_dir}/fastd.conf":
    ensure  => file,
    owner   => 'root',
    group   => 'root',
    mode    => '0644',
    content => epp('ffnord/fastd/fastd.conf.epp', {
      'instance'  => $instance,
      'mesh_code' => $mesh_code,
      'vpn_mac'   => $vpn_mac,
      'port'      => $fastd_port,
      'mtu'       => $mesh_mtu,
      'methods'   => $fastd_methods,
      'verify'    => $fastd_verify,
      'log_level' => $fastd_log_level,
    }),
    notify  => Service["fastd@${instance}"],
  }

  file { "${config_dir}/secret.conf":
    ensure    => file,
    owner     => 'root',
    group     => 'root',
    mode      => '0600',
    show_diff => false,
    content   => Sensitive("secret \"${secret}\";\n"),
    notify    => Service["fastd@${instance}"],
  }

  vcsrepo { "${config_dir}/peers":
    ensure   => present,
    provider => git,
    source   => $fastd_peers_git,
    require  => File[$config_dir],
    notify   => Service["fastd@${instance}"],
  }

  file { "${config_dir}/peers/.git/hooks/post-merge":
    ensure  => file,
    owner   => 'root',
    group   => 'root',
    mode    => '0755',
    content => "#!/bin/sh\n/usr/local/bin/update-fastd-keys reload\n",
    require => Vcsrepo["${config_dir}/peers"],
  }

  service { "fastd@${instance}":
    ensure  => running,
    enable  => true,
    require => [
      Class['ffnord::fastd'],
      Exec['ffnord-fastd-daemon-reload'],
      Ffnord::Batman_adv::Interface[$mesh_code],
    ],
  }

  ffnord::firewall::service { "fastd-${mesh_interface}":
    ports  => [$fastd_port],
    protos => ['udp'],
    chains => ['wan'],
  }

  file_line { "ffnord-bashrc-fastd-query-${mesh_interface}":
    path => '/root/.bashrc',
    line => "alias fastd-query-${mesh_interface}='FASTD_SOCKET=/run/fastd-status.${instance}.sock fastd-query'",
  }

  @ffnord::etckeeper::ignore { "${config_dir}/peers": }

  @ffnord::monitor::nrpe::check_command { "fastd_${mesh_interface}":
    command => "check_procs -c 1:1 -w 1:1 -C fastd -a \"${instance}\"",
  }

  @ffnord::monitor::zabbix::check_script { "${mesh_interface}_fastdcons":
    key        => "fastd_connections_${mesh_interface}",
    mesh_code  => $mesh_code,
    scriptname => 'fastd_connections',
    extra      => $mesh_interface,
    sudo       => true,
  }

  @ffnord::monitor::zabbix::check_script { "${mesh_interface}_fastdcons6":
    key        => "fastd_connections6_${mesh_interface}",
    mesh_code  => $mesh_code,
    scriptname => 'fastd_connections6',
    extra      => $mesh_interface,
    sudo       => true,
  }
}
