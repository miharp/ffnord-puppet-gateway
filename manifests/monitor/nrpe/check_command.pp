# @summary Define an NRPE check `check_<title>`.
#
# @param command
#   Plugin with arguments, relative to the plugin directory.
define ffnord::monitor::nrpe::check_command (
  String[1] $command,
) {
  file { "/etc/nagios/nrpe.d/check_${title}.cfg":
    ensure  => file,
    owner   => 'root',
    group   => 'root',
    mode    => '0644',
    content => "command[check_${title}]=${ffnord::monitor::nrpe::plugin_dir}/${command}\n",
    require => Package[$ffnord::monitor::nrpe::package_names],
    notify  => Service[$ffnord::monitor::nrpe::service_name],
  }
}
