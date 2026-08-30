# frozen_string_literal: true

# Shared parameters for the ffnord specs.
module FfnordSpec
  # Render a Ruby hash as Puppet resource attributes.
  def self.attributes(hash)
    hash.map { |key, value| "#{key} => #{value.inspect}" }.join(', ')
  end

  BASE_PARAMS = {
    router_id: '10.35.0.1',
    icvpn_as: 65_035,
    wan_devices: ['eth0'],
  }.freeze

  MESH_PARAMS = {
    mesh_name: 'Freifunk Gotham City',
    mesh_as: 65_035,
    mesh_mac: 'de:ad:be:ef:de:ad',
    vpn_mac: 'de:ad:be:ff:de:ad',
    range_ipv4: '10.35.0.0/16',
    mesh_ipv4: '10.35.0.1/19',
    mesh_ipv6: 'fd35:f308:a922::ff00/64',
    mesh_peerings: {
      'gc-gw1' => { 'ipv4' => '10.35.5.1', 'ipv6' => 'fd35:f308:a922::ff01' },
    },
    fastd_peers_git: 'https://git.example.net/ffgc/peers.git',
    fastd_secret: '0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef',
    fastd_port: 11_280,
    dhcp_ranges: ['10.35.0.2 10.35.0.254', '10.35.1.1 10.35.1.254'],
    dns_servers: ['10.35.5.1'],
  }.freeze

  BASE_CLASS = <<~PUPPET
    class { 'ffnord':
      router_id   => '10.35.0.1',
      icvpn_as    => 65035,
      wan_devices => ['eth0'],
    }
  PUPPET

  MESH = <<~PUPPET
    ffnord::mesh { 'ffgc':
      mesh_name       => 'Freifunk Gotham City',
      mesh_as         => 65035,
      mesh_mac        => 'de:ad:be:ef:de:ad',
      vpn_mac         => 'de:ad:be:ff:de:ad',
      range_ipv4      => '10.35.0.0/16',
      mesh_ipv4       => '10.35.0.1/19',
      mesh_ipv6       => 'fd35:f308:a922::ff00/64',
      fastd_peers_git => 'https://git.example.net/ffgc/peers.git',
      fastd_secret    => '0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef',
      fastd_port      => 11280,
      dhcp_ranges     => ['10.35.0.2 10.35.0.254'],
    }
  PUPPET
end
