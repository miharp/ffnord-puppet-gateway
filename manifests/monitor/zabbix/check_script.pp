# @summary A Zabbix user parameter backed by one of the module's check scripts.
#
# @param scriptname
#   Script in `/opt/bin/zabbix/scripts` without the `.sh` suffix.
# @param mesh_code
#   Mesh the check refers to, passed as first argument; `all` for host
#   wide checks.
# @param key
#   Zabbix item key. Defaults to `<scriptname>_<mesh_code>[_<extra>]`.
# @param sudo
#   Run the script as root.
# @param extra
#   Additional argument passed to the script.
define ffnord::monitor::zabbix::check_script (
  String[1] $scriptname,
  Variant[Ffnord::Mesh_code, Enum['all']] $mesh_code = 'all',
  Optional[String[1]] $key = undef,
  Boolean $sudo = false,
  Optional[String[1]] $extra = undef,
) {
  $item_key = pick($key, [$scriptname, $mesh_code, $extra].filter |$part| { $part =~ NotUndef }.join('_'))
  $prefix = $sudo ? {
    true    => 'sudo ',
    default => '',
  }
  $command = ["/opt/bin/zabbix/scripts/${scriptname}.sh", $mesh_code, $extra].filter |$arg| { $arg =~ NotUndef }.join(' ')

  file { "${ffnord::monitor::zabbix::config_dir}/userparameter_${title}.conf":
    ensure  => file,
    owner   => 'root',
    group   => 'root',
    mode    => '0644',
    content => "UserParameter=${item_key},${prefix}${command}\n",
    require => Package[$ffnord::monitor::zabbix::package_name],
    notify  => Service[$ffnord::monitor::zabbix::service_name],
  }
}
