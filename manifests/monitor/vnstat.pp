# @summary Traffic accounting with vnstat.
#
# @param package_name
#   Package providing vnstat.
#
# @api private
class ffnord::monitor::vnstat (
  String[1] $package_name,
) {
  assert_private()

  package { $package_name:
    ensure => installed,
  }

  service { 'vnstat':
    ensure  => running,
    enable  => true,
    require => Package[$package_name],
  }

  @ffnord::monitor::nrpe::check_command { 'vnstatd':
    command => 'check_procs -c 1:1 -w 1:1 -C vnstatd',
  }
}
