# @summary Install mosh and open its port range on the WAN zone.
#
# @param package_name
#   Package providing mosh.
class ffnord::mosh (
  String[1] $package_name,
) {
  include ffnord

  package { $package_name:
    ensure => installed,
  }

  ffnord::firewall::service { 'mosh':
    protos => ['udp'],
    ports  => ['60000-61000'],
    chains => ['wan'],
  }
}
