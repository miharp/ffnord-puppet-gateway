# frozen_string_literal: true

require 'spec_helper'

describe 'ffnord::cidr' do
  it 'splits an IPv4 address' do
    expect(subject).to run.with_params('10.35.0.1/19').and_return(
      'address' => '10.35.0.1', 'network' => '10.35.0.0', 'prefixlen' => 19, 'netmask' => '255.255.224.0',
    )
  end

  it 'splits an IPv6 address' do
    expect(subject).to run.with_params('fd35:f308:a922::ff00/64').and_return(
      'address' => 'fd35:f308:a922::ff00', 'network' => 'fd35:f308:a922::', 'prefixlen' => 64, 'netmask' => 'ffff:ffff:ffff:ffff::',
    )
  end

  it { is_expected.to run.with_params('198.51.100.8/29').and_return('address' => '198.51.100.8', 'network' => '198.51.100.8', 'prefixlen' => 29, 'netmask' => '255.255.255.248') }
  it { is_expected.to run.with_params('10.35.0.1').and_raise_error(ArgumentError) }
  it { is_expected.to run.with_params('not an address/8').and_raise_error(ArgumentError) }
end
