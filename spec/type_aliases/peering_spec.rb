# frozen_string_literal: true

require 'spec_helper'

describe 'Ffnord::Peering' do
  it { is_expected.to allow_value('ipv4' => '10.35.5.1', 'ipv6' => 'fd35:f308:a922::ff01') }
  it { is_expected.not_to allow_values({ 'ipv4' => '10.35.5.1' }, { 'ipv4' => '10.35.5.1/19', 'ipv6' => 'fd35:f308:a922::ff01' }) }
end
