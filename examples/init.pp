# A gateway for one community with ICVPN, an anonymising VPN uplink and
# monitoring. Adjust the addresses and secrets; see README.md.
class { 'ffnord':
  router_id   => '10.35.0.1',
  icvpn_as    => 65035,
  wan_devices => ['eth0'],
}

ffnord::mesh { 'ffgc':
  mesh_name       => 'Freifunk Gotham City',
  mesh_as         => 65035,
  mesh_mac        => 'de:ad:be:ef:de:ad',
  vpn_mac         => 'de:ad:be:ff:de:ad',
  range_ipv4      => '10.35.0.0/16',
  mesh_ipv4       => '10.35.0.1/19',
  mesh_ipv6       => 'fd35:f308:a922::ff00/64',
  mesh_peerings   => {
    'gc-gw1' => { 'ipv4' => '10.35.5.1', 'ipv6' => 'fd35:f308:a922::ff01' },
    'gc-gw2' => { 'ipv4' => '10.35.10.1', 'ipv6' => 'fd35:f308:a922::ff02' },
  },
  fastd_peers_git => 'https://git.example.net/ffgc/peers.git',
  fastd_secret    => Sensitive('0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef'),
  fastd_port      => 11280,
  dhcp_ranges     => ['10.35.0.2 10.35.0.254', '10.35.1.1 10.35.1.254'],
  dns_servers     => ['10.35.5.1', '10.35.10.1'],
}

ffnord::named::zone { 'ffgc':
  zone_git     => 'https://git.example.net/ffgc/dns.git',
  exclude_meta => 'gothamcity',
}

ffnord::dhcpd::static { 'ffgc':
  static_git => 'https://git.example.net/ffgc/dhcp-static.git',
}

class { 'ffnord::icvpn':
  tinc_name        => 'gothamcity1',
  tinc_private_key => Sensitive("-----BEGIN RSA PRIVATE KEY-----\n...\n-----END RSA PRIVATE KEY-----\n"),
  ipv4_address     => '10.207.0.1',
  ipv6_address     => 'fec0::a:cf:0:35',
  exclude_peerings => ['gothamcity'],
}

class { 'ffnord::vpn':
  provider => 'hideio',
  server   => 'nl-7.hide.io',
  port     => 3478,
  user     => 'wayne',
  password => Sensitive('brucessecretpw'),
}

class { 'ffnord::monitor::nrpe':
  allowed_hosts => ['10.35.31.1'],
}

class { 'ffnord::monitor::zabbix':
  server => '10.35.31.1',
}

class { 'ffnord::alfred':
  master => true,
}

class { 'ffnord::nullmailer':
  adminaddr     => 'noc@example.net',
  defaultdomain => 'example.net',
  remotes       => ['mx.example.net smtp --port=587 --starttls'],
}

include ffnord::etckeeper
include ffnord::mosh
include ffnord::rsyslog
