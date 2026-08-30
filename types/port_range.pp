# @summary A single port or an iptables port range such as `60000-61000`.
type Ffnord::Port_range = Variant[Stdlib::Port, Pattern[/\A\d{1,5}-\d{1,5}\z/]]
