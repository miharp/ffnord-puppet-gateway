# @summary Track `/etc` with etckeeper, ignoring the git checkouts managed by this module.
#
# @param package_name
#   Package providing etckeeper.
class ffnord::etckeeper (
  String[1] $package_name,
) {
  include ffnord

  # The ignore list must be in place before etckeeper's first commit.
  file { '/etc/.gitignore':
    ensure  => file,
    owner   => 'root',
    group   => 'root',
    mode    => '0600',
    replace => false,
    content => '',
  }

  file_line { 'etckeeper-ignore-dotfiles':
    path    => '/etc/.gitignore',
    line    => '.*',
    require => File['/etc/.gitignore'],
    before  => Package[$package_name],
  }

  file_line { 'etckeeper-unignore-etckeeper':
    path    => '/etc/.gitignore',
    line    => '!.etckeeper',
    require => File['/etc/.gitignore'],
    before  => Package[$package_name],
  }

  Ffnord::Etckeeper::Ignore <| |>

  package { $package_name:
    ensure => installed,
  }
}
