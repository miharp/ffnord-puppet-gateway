# @summary Install the batman-adv control tool.
#
# The kernel module is loaded by `ffnord::config`; the per mesh interfaces
# are created by `ffnord::batman_adv::interface`.
#
# @param package_name
#   Package providing `batctl`.
#
# @api private
class ffnord::batman_adv (
  String[1] $package_name,
) {
  assert_private()

  package { $package_name:
    ensure => installed,
  }
}
