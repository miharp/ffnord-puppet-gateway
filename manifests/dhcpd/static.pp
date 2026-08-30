# @summary Include static DHCP leases of a mesh from a git repository.
#
# The repository must contain a file `static.conf` with absolute paths
# below `/etc/dhcp/statics/<title>/`. It is pulled every 30 minutes and
# the DHCP server is restarted when it changes. The title should be the
# mesh code.
#
# @example
#   ffnord::dhcpd::static { 'ffgc':
#     static_git => 'https://git.example.net/ffgc/dhcp-static.git',
#   }
#
# @param static_git
#   Git repository with the static leases.
define ffnord::dhcpd::static (
  String[1] $static_git,
) {
  unless defined(Class['ffnord']) {
    fail('ffnord::dhcpd::static requires the ffnord class to be declared first')
  }

  $repo = "/etc/dhcp/statics/${title}"

  vcsrepo { $repo:
    ensure   => present,
    provider => git,
    source   => $static_git,
    require  => File['/etc/dhcp/statics'],
    notify   => Service[$ffnord::dhcpd::service_name],
  }

  file { "${repo}/.git/hooks/post-merge":
    ensure  => file,
    owner   => 'root',
    group   => 'root',
    mode    => '0755',
    content => "#!/bin/sh\n/usr/local/bin/update-statics reload\n",
    require => Vcsrepo[$repo],
  }

  concat::fragment { "ffnord-dhcpd-static-${title}":
    target  => '/etc/dhcp/dhcpd.conf',
    order   => '20',
    content => "include \"${repo}/static.conf\";\n",
    require => Vcsrepo[$repo],
  }
}
