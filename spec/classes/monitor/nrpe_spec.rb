# frozen_string_literal: true

require 'spec_helper'

describe 'ffnord::monitor::nrpe' do
  on_supported_os.each do |os, os_facts|
    context "on #{os}" do
      let(:facts) { os_facts }
      let(:pre_condition) { FfnordSpec::BASE_CLASS + FfnordSpec::MESH }
      let(:params) { { allowed_hosts: ['10.35.31.1', 'fd35:f308:a922::1f01'] } }

      it { is_expected.to compile.with_all_deps }
      it { is_expected.to contain_package('nagios-nrpe-server') }
      it { is_expected.to contain_package('monitoring-plugins-basic') }
      it { is_expected.to contain_file('/etc/nagios/nrpe.d/allowed_hosts.cfg').with_content("allowed_hosts=127.0.0.1,10.35.31.1,fd35:f308:a922::1f01\n") }
      it { is_expected.to contain_file('/etc/nagios/nrpe.d/check_apt.cfg').with_content("command[check_apt]=/usr/lib/nagios/plugins/check_apt -t 30\n") }
      it { is_expected.to contain_service('nagios-nrpe-server').with_ensure('running') }
      it { is_expected.to contain_file('/etc/iptables.d/500-Allow-nrpe').with_content(%r{-A wan-input -p tcp -m tcp --dport 5666}) }

      it 'realizes the checks of the services' do
        expect(subject).to contain_file('/etc/nagios/nrpe.d/check_dhcpd.cfg')
          .with_content("command[check_dhcpd]=/usr/lib/nagios/plugins/check_procs -c 1:1 -w 1:1 -C dhcpd\n")
          .that_notifies('Service[nagios-nrpe-server]')
        expect(subject).to contain_file('/etc/nagios/nrpe.d/check_named.cfg')
        expect(subject).to contain_file('/etc/nagios/nrpe.d/check_radvd.cfg')
        expect(subject).to contain_file('/etc/nagios/nrpe.d/check_bird.cfg')
        expect(subject).to contain_file('/etc/nagios/nrpe.d/check_vnstatd.cfg')
        expect(subject).to contain_file('/etc/nagios/nrpe.d/check_fastd_ffgc.cfg')
          .with_content(%r{check_procs -c 1:1 -w 1:1 -C fastd -a "ffgc-mvpn"$})
      end
    end
  end
end
