# @summary Name of a fastd instance, at most ten characters so that `<name>-mvpn` fits an interface name.
type Ffnord::Interface = Pattern[/\A[a-z0-9][a-z0-9_-]{0,9}\z/]
