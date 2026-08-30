# frozen_string_literal: true

require 'spec_helper'

describe 'Ffnord::Interface' do
  it { is_expected.to allow_values('ffgc', 'ffgc-old', 'ffgc_2', '0123456789') }
  it { is_expected.not_to allow_values('01234567890', 'FFGC', '-ffgc', '') }
end
