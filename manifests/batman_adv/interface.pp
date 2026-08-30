# @summary Create the batman-adv interface `bat-<mesh code>` attached to the mesh bridge.
#
# The MAC address of the batman interface is pinned with a dummy interface
# so that it survives fastd restarts.
#
# @param mesh_mac
#   MAC address of the batman interface.
# @param mesh_hop_penalty
#   batman-adv hop penalty of this gateway.
# @param batman_it
#   Originator interval in milliseconds.
#
# @api private
define ffnord::batman_adv::interface (
  Stdlib::MAC $mesh_mac,
  Integer[0, 255] $mesh_hop_penalty = 60,
  Integer[1] $batman_it = 5000,
) {
  assert_private()

  file { "/etc/network/interfaces.d/${title}-batman":
    ensure  => file,
    owner   => 'root',
    group   => 'root',
    mode    => '0644',
    content => epp('ffnord/network/batman.epp', {
      'mesh_code'        => $title,
      'mesh_mac'         => $mesh_mac,
      'mesh_hop_penalty' => $mesh_hop_penalty,
      'batman_it'        => $batman_it,
    }),
    require => Class['ffnord::batman_adv'],
  }

  file_line { "ffnord-bashrc-batctl-${title}":
    path => '/root/.bashrc',
    line => "alias batctl-${title}='batctl meshif bat-${title}'",
  }

  ffnord::firewall::device { "bat-${title}":
    chain => 'bat',
  }

  @ffnord::monitor::zabbix::check_script { "${title}_gwmode":
    mesh_code  => $title,
    scriptname => 'batman-gateway-mode-enabled',
    sudo       => true,
  }

  @ffnord::monitor::zabbix::check_script { "${title}_maxmetric":
    mesh_code  => $title,
    scriptname => 'batman-maximum-gateway-metric',
    sudo       => true,
  }

  @ffnord::monitor::zabbix::check_script { "${title}_gwcount":
    mesh_code  => $title,
    scriptname => 'batman-visible-gateway-count',
    sudo       => true,
  }
}
