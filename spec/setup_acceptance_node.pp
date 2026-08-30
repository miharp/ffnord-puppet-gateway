# Prepare an acceptance node: local git repositories that stand in for the
# community's fastd peers, DNS zone and static DHCP leases, tools used by
# the tests, and IPv6 which is disabled in containers by default.
package { ['git', 'bind9-dnsutils']:
  ensure => installed,
}

exec { 'enable ipv6 for the mesh bridge':
  command => '/usr/sbin/sysctl -w net.ipv6.conf.all.disable_ipv6=0 net.ipv6.conf.default.disable_ipv6=0',
  unless  => '/usr/bin/test "$(/usr/sbin/sysctl -n net.ipv6.conf.all.disable_ipv6)" = 0',
}

file { ['/srv/git', '/srv/seed', '/srv/seed/peers', '/srv/seed/dns', '/srv/seed/dhcp-static']:
  ensure => directory,
}

file { '/srv/seed/peers/gc-node1':
  ensure  => file,
  content => "key \"0000000000000000000000000000000000000000000000000000000000000001\";\n",
}

file { '/srv/seed/dns/ffgc.conf':
  ensure  => file,
  content => "zone \"ffgc.test\" { type master; file \"/etc/bind/zones/ffgc/ffgc.test.zone\"; };\n",
}

file { '/srv/seed/dns/ffgc.test.zone':
  ensure  => file,
  content => "\$TTL 3600\n@ IN SOA ns.ffgc.test. hostmaster.ffgc.test. ( 1 3600 900 604800 300 )\n@ IN NS ns.ffgc.test.\nns IN A 10.35.0.1\ngw IN A 10.35.0.1\n",
}

file { '/srv/seed/dhcp-static/static.conf':
  ensure  => file,
  content => "host gc-static1 { hardware ethernet de:ad:be:ef:00:01; fixed-address 10.35.1.10; }\n",
}

['peers', 'dns', 'dhcp-static'].each |String $repo| {
  exec { "seed ${repo} repository":
    command => "/usr/bin/git -C /srv/seed/${repo} init -q && /usr/bin/git -C /srv/seed/${repo} -c user.name=seed -c user.email=seed@example.test add -A && /usr/bin/git -C /srv/seed/${repo} -c user.name=seed -c user.email=seed@example.test commit -qm seed && /usr/bin/git clone -q --bare /srv/seed/${repo} /srv/git/${repo}.git",
    creates => "/srv/git/${repo}.git",
    require => [Package['git'], File["/srv/seed/${repo}"]],
  }
}
