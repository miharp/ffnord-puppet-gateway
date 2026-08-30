# @summary Watch the uplink and toggle the batman gateway mode accordingly.
#
# `check-gateway` runs every minute, pings `ffnord::gw_control_ips` and
# switches the batman-adv gateway mode (and with it DHCP and router
# advertisements) off while the uplink is unusable or the host is in
# maintenance mode.
#
# @param gw_interface
#   Interface that must exist for the uplink to be considered present.
#   Leave unset to skip the interface check.
# @param gw_service
#   Systemd unit that is started when it is found inactive.
#
# @api private
class ffnord::checkgw (
  Optional[String[1]] $gw_interface = undef,
  Optional[String[1]] $gw_service = undef,
) {
  assert_private()

  file { '/usr/local/bin/check-gateway':
    ensure => file,
    owner  => 'root',
    group  => 'root',
    mode   => '0755',
    source => 'puppet:///modules/ffnord/usr/local/bin/check-gateway',
  }

  ffnord::config::field { 'GW_CONTROL_IP':
    value => $ffnord::gw_control_ips,
  }

  $interface_value = $gw_interface ? {
    undef   => '',
    default => $gw_interface,
  }

  $service_value = $gw_service ? {
    undef   => '',
    default => $gw_service,
  }

  ffnord::config::field { 'GW_INTERFACE':
    value => $interface_value,
  }

  ffnord::config::field { 'GW_SERVICE':
    value => $service_value,
  }

  cron { 'check-gateway':
    command => '/usr/local/bin/check-gateway',
    user    => 'root',
    minute  => '*',
    require => File['/usr/local/bin/check-gateway'],
  }
}
