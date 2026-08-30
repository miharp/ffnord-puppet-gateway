# frozen_string_literal: true

require 'spec_helper'

describe 'ffnord::nullmailer' do
  on_supported_os.each do |os, os_facts|
    context "on #{os}" do
      let(:facts) { os_facts }
      let(:params) { { adminaddr: 'noc@example.net', defaultdomain: 'example.net', remotes: ['mx.example.net smtp --port=587 --starttls'] } }

      it { is_expected.to compile.with_all_deps }
      it { is_expected.to contain_file('/etc/nullmailer/adminaddr').with_content("noc@example.net\n").that_notifies('Service[nullmailer]') }
      it { is_expected.to contain_file('/etc/nullmailer/remotes').with_owner('mail').with_mode('0600').with_content("mx.example.net smtp --port=587 --starttls\n") }
      it { is_expected.to contain_service('nullmailer').with_ensure('running') }
    end
  end
end
