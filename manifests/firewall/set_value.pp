# @summary Write a value to a sysfs or procfs path when the firewall is built.
#
# `build-firewall` collects these into `/etc/rclocal.d/firewall-values`,
# so the value is also restored on boot.
#
# @param path
#   File to write to.
# @param value
#   Value to write.
define ffnord::firewall::set_value (
  Stdlib::Absolutepath $path,
  String[1] $value,
) {
  file { "/etc/iptables.d/000-file-value-${title}":
    ensure  => file,
    owner   => 'root',
    group   => 'root',
    mode    => '0644',
    content => "set_value ${path} ${value}\n",
    require => File['/etc/iptables.d'],
  }
}
