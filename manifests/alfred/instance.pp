# @summary alfred and batadv-vis services of one mesh.
#
# Declared virtually by `ffnord::mesh` and realized by `ffnord::alfred`.
# The title is the mesh code.
#
# @api private
define ffnord::alfred::instance () {
  assert_private()

  service { ["alfred@${title}", "batadv-vis@${title}"]:
    ensure  => running,
    enable  => true,
    require => [
      Exec['ffnord-alfred-daemon-reload'],
      File['/etc/default/ffnord-alfred'],
      Package[$ffnord::alfred::package_name],
      Ffnord::Batman_adv::Interface[$title],
    ],
  }

  File['/etc/default/ffnord-alfred'] ~> Service["alfred@${title}"]
}
