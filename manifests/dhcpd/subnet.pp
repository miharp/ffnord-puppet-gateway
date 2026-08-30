# @summary DHCP pool of a mesh.
#
# Nothing is configured when `ranges` is empty; the title is the mesh
# bridge (`br-<mesh code>`).
#
# @param mesh_code
#   Mesh the pool belongs to.
# @param ipv4_address
#   Gateway address handed out as router, DNS and NTP server.
# @param ipv4_network
#   Network address of the mesh.
# @param ipv4_netmask
#   Netmask of the mesh.
# @param ranges
#   Address pools as `first last`.
# @param dns_servers
#   Additional DNS servers announced to the clients.
#
# @api private
define ffnord::dhcpd::subnet (
  Ffnord::Mesh_code $mesh_code,
  Stdlib::IP::Address::V4::Nosubnet $ipv4_address,
  Stdlib::IP::Address::V4::Nosubnet $ipv4_network,
  Stdlib::IP::Address::V4::Nosubnet $ipv4_netmask,
  Array[Ffnord::Dhcp_range] $ranges = [],
  Array[Stdlib::IP::Address::V4::Nosubnet] $dns_servers = [],
) {
  assert_private()

  unless $ranges.empty {
    file { "/etc/dhcp/ffnord.d/${title}.conf":
      ensure  => file,
      owner   => 'root',
      group   => 'root',
      mode    => '0644',
      content => epp('ffnord/dhcp/subnet.conf.epp', {
        'interface'    => $title,
        'mesh_code'    => $mesh_code,
        'ipv4_address' => $ipv4_address,
        'ipv4_network' => $ipv4_network,
        'ipv4_netmask' => $ipv4_netmask,
        'ranges'       => $ranges,
        'dns_servers'  => $dns_servers,
      }),
      require => File['/etc/dhcp/ffnord.d'],
      notify  => Service[$ffnord::dhcpd::service_name],
    }

    concat::fragment { "ffnord-dhcpd-interface-${title}":
      target  => $ffnord::dhcpd::defaults_path,
      order   => '10',
      content => " ${title}",
    }

    concat::fragment { "ffnord-dhcpd-subnet-${title}":
      target  => '/etc/dhcp/dhcpd.conf',
      order   => '10',
      content => "include \"/etc/dhcp/ffnord.d/${title}.conf\";\n",
      require => File["/etc/dhcp/ffnord.d/${title}.conf"],
    }

    @ffnord::monitor::zabbix::check_script { "${mesh_code}_free_dhcppool":
      mesh_code  => $mesh_code,
      scriptname => 'dhcp-pool-usage',
      extra      => 'free',
    }

    @ffnord::monitor::zabbix::check_script { "${mesh_code}_used_dhcppool":
      mesh_code  => $mesh_code,
      scriptname => 'dhcp-pool-usage',
      extra      => 'used',
    }
  }
}
