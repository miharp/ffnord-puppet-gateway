# frozen_string_literal: true

require 'spec_helper'

describe 'Ffnord::As' do
  it { is_expected.to allow_values(1, 65_035, 4_294_967_295) }
  it { is_expected.not_to allow_values(0, '65035', 4_294_967_296) }
end
