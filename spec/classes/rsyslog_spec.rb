# frozen_string_literal: true

require 'spec_helper'

describe 'ffnord::rsyslog' do
  on_supported_os.each do |os, os_facts|
    context "on #{os}" do
      let(:facts) { os_facts }

      it { is_expected.to compile.with_all_deps }
      it { is_expected.to contain_package('rsyslog') }
      it { is_expected.to contain_file('/etc/rsyslog.d/fastd.conf').that_notifies('Service[rsyslog]') }
      it { is_expected.to contain_file('/etc/logrotate.d/fastd') }
      it { is_expected.to contain_file('/var/log/fastd').with_ensure('directory') }
    end
  end
end
