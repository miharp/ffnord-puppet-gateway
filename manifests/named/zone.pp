# @summary Serve a zone whose files are kept in a git repository.
#
# The repository is checked out to `/etc/bind/zones/<title>` and must
# contain `<title>.conf` with the zone statements; file paths in it have
# to be absolute. It is pulled every 30 minutes and bind9 is reloaded on
# changes.
#
# @example
#   ffnord::named::zone { 'ffgc':
#     zone_git     => 'https://git.example.net/ffgc/dns.git',
#     exclude_meta => 'gothamcity',
#   }
#
# @param zone_git
#   Git repository with the zone files.
# @param exclude_meta
#   Name of a community in icvpn-meta whose forward zone is skipped
#   because it is served by this zone.
define ffnord::named::zone (
  String[1] $zone_git,
  Optional[String[1]] $exclude_meta = undef,
) {
  unless defined(Class['ffnord']) {
    fail('ffnord::named::zone requires the ffnord class to be declared first')
  }

  $repo = "/etc/bind/zones/${title}"

  vcsrepo { $repo:
    ensure   => present,
    provider => git,
    source   => $zone_git,
    require  => File['/etc/bind/zones'],
    notify   => Service[$ffnord::named::service_name],
  }

  file { "${repo}/.git/hooks/post-merge":
    ensure  => file,
    owner   => 'root',
    group   => 'root',
    mode    => '0755',
    content => "#!/bin/sh\n/usr/local/bin/update-zones reload\n",
    require => Vcsrepo[$repo],
  }

  concat::fragment { "ffnord-named-zone-${title}":
    target  => '/etc/bind/named.conf.ffnord-zones',
    order   => '10',
    content => "include \"${repo}/${title}.conf\";\n",
    require => Vcsrepo[$repo],
  }

  if $exclude_meta {
    ffnord::config::field { "DNS_ZONE_EXCLUDE_${exclude_meta}":
      value  => $exclude_meta,
      notify => Exec['ffnord-update-meta'],
    }
  }
}
