# @summary A DHCP pool given as `first last`, e.g. `10.35.0.2 10.35.0.254`.
type Ffnord::Dhcp_range = Pattern[/\A\d{1,3}(\.\d{1,3}){3} \d{1,3}(\.\d{1,3}){3}\z/]
