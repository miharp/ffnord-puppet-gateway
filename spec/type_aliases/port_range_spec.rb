# frozen_string_literal: true

require 'spec_helper'

describe 'Ffnord::Port_range' do
  it { is_expected.to allow_values(22, 65_535, '60000-61000') }
  it { is_expected.not_to allow_values(0, 65_536, '22', 'ssh', '60000-') }
end
