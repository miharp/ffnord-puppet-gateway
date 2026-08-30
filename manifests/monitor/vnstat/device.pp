# @summary Account the traffic of an interface with vnstat.
#
# The title is the interface name.
define ffnord::monitor::vnstat::device () {
  include ffnord::monitor::vnstat

  exec { "vnstat-add-${title}":
    command => "/usr/bin/vnstat --add -i ${title}",
    unless  => "/usr/bin/vnstat --dbiflist 1 | /bin/grep -qx ${title}",
    require => Package[$ffnord::monitor::vnstat::package_name],
    notify  => Service['vnstat'],
  }
}
