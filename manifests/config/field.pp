# @summary Set a variable in `/etc/ffnord`.
#
# `/etc/ffnord` is a shell snippet sourced by the helper scripts
# (`check-gateway`, `update-meta`, ...). Booleans are written as
# `true`/`false`, arrays as bash arrays.
#
# @param value
#   Value of the variable named by the resource title.
#
# @api private
define ffnord::config::field (
  Variant[String, Integer, Boolean, Array[String[1]]] $value,
) {
  assert_private()

  $line = $value ? {
    Array   => "${title}=( ${value.join(' ')} )",
    Boolean => "${title}=${value}",
    default => "${title}=${value}",
  }

  concat::fragment { "ffnord-field-${title}":
    target  => '/etc/ffnord',
    order   => '10',
    content => "${line}\n",
  }
}
