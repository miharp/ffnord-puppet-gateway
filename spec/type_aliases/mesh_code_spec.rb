# frozen_string_literal: true

require 'spec_helper'

describe 'Ffnord::Mesh_code' do
  it { is_expected.to allow_values('ffgc', 'ffki', 'ff01', 'a1234567') }
  it { is_expected.not_to allow_values('FFGC', 'ff-gc', 'f', '1ffgc', 'toolongcode') }
end
