# frozen_string_literal: true

require 'ipaddr'

# @summary Split an IPv4 or IPv6 address in CIDR notation into its parts.
#
# @example
#   ffnord::cidr('10.35.0.1/19')
#   # => { 'address' => '10.35.0.1', 'network' => '10.35.0.0', 'prefixlen' => 19, 'netmask' => '255.255.224.0' }
#   ffnord::cidr('fd35:f308:a922::ff00/64')
#   # => { 'address' => 'fd35:f308:a922::ff00', 'network' => 'fd35:f308:a922::', 'prefixlen' => 64, 'netmask' => 'ffff:ffff:ffff:ffff::' }
Puppet::Functions.create_function(:'ffnord::cidr') do
  # @param cidr Address with prefix length, e.g. `10.35.0.1/19`.
  # @return [Struct] The host address, the network address, the prefix length and the netmask.
  dispatch :cidr do
    param 'Variant[Stdlib::IP::Address::V4::CIDR, Stdlib::IP::Address::V6::CIDR]', :cidr
    return_type 'Struct[{ address => String[1], network => String[1], prefixlen => Integer[0, 128], netmask => String[1] }]'
  end

  def cidr(cidr)
    address, prefixlen = cidr.split('/', 2)
    prefixlen = prefixlen.to_i
    network = IPAddr.new(cidr)
    all_ones = network.ipv6? ? IPAddr.new('ffff:ffff:ffff:ffff:ffff:ffff:ffff:ffff') : IPAddr.new('255.255.255.255')

    {
      'address' => address,
      'network' => network.to_s,
      'prefixlen' => prefixlen,
      'netmask' => all_ones.mask(prefixlen).to_s,
    }
  end
end
