# @summary Addresses of a local BGP peer, i.e. another gateway of the same community.
type Ffnord::Peering = Struct[{
  ipv4 => Stdlib::IP::Address::V4::Nosubnet,
  ipv6 => Stdlib::IP::Address::V6::Nosubnet,
}]
