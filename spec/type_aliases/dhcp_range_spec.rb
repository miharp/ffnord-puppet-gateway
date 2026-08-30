# frozen_string_literal: true

require 'spec_helper'

describe 'Ffnord::Dhcp_range' do
  it { is_expected.to allow_values('10.35.0.2 10.35.0.254') }
  it { is_expected.not_to allow_values('10.35.0.2', '10.35.0.2-10.35.0.254', '10.35.0.2  10.35.0.254') }
end
