# @summary Relay local mail through nullmailer.
#
# @example
#   class { 'ffnord::nullmailer':
#     adminaddr     => 'noc@example.net',
#     defaultdomain => 'example.net',
#     remotes       => ['mx.example.net smtp --port=587 --starttls'],
#   }
#
# @param adminaddr
#   Address that receives mail for local users.
# @param defaultdomain
#   Domain appended to unqualified addresses.
# @param remotes
#   Relay hosts, one `host protocol [options]` entry each.
# @param package_name
#   Package providing nullmailer.
class ffnord::nullmailer (
  String[1] $adminaddr,
  Stdlib::Fqdn $defaultdomain,
  Array[String[1], 1] $remotes,
  String[1] $package_name,
) {
  package { $package_name:
    ensure => installed,
  }

  file {
    default:
      ensure  => file,
      owner   => 'root',
      group   => 'root',
      mode    => '0644',
      require => Package[$package_name],
      notify  => Service['nullmailer'],
    ;
    '/etc/nullmailer/adminaddr':
      content => "${adminaddr}\n",
    ;
    '/etc/nullmailer/defaultdomain':
      content => "${defaultdomain}\n",
    ;
    # Read by nullmailer-send, which runs as the mail user.
    '/etc/nullmailer/remotes':
      owner   => 'mail',
      group   => 'mail',
      mode    => '0600',
      content => "${remotes.join("\n")}\n",
    ;
  }

  service { 'nullmailer':
    ensure  => running,
    enable  => true,
    require => Package[$package_name],
  }
}
