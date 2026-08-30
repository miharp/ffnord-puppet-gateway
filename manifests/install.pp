# @summary Install the packages shared by all gateway services.
#
# @param package_names
#   Packages to install. Feature specific packages are managed by the
#   feature classes.
#
# @api private
class ffnord::install (
  Array[String[1]] $package_names,
) {
  assert_private()

  package { $package_names:
    ensure => installed,
  }
}
