# @summary Exclude a path below `/etc` from etckeeper.
#
# Declared virtually by the classes that check out repositories below
# `/etc` and realized by `ffnord::etckeeper`. The title is the absolute
# path.
#
# @api private
define ffnord::etckeeper::ignore () {
  assert_private()

  unless $title =~ /\A\/etc\/./ {
    fail("ffnord::etckeeper::ignore: '${title}' is not below /etc")
  }

  file_line { "etckeeper-ignore-${title}":
    path    => '/etc/.gitignore',
    line    => regsubst($title, '\A/etc/', ''),
    require => File['/etc/.gitignore'],
    before  => Package[$ffnord::etckeeper::package_name],
  }
}
