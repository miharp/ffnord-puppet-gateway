# frozen_string_literal: true

require 'spec_helper'

describe 'ffnord::named::zone' do
  on_supported_os.each do |os, os_facts|
    context "on #{os}" do
      let(:facts) { os_facts }
      let(:pre_condition) { FfnordSpec::BASE_CLASS }
      let(:title) { 'ffgc' }
      let(:params) { { zone_git: 'https://git.example.net/ffgc/dns.git' } }

      it { is_expected.to compile.with_all_deps }
      it { is_expected.to contain_vcsrepo('/etc/bind/zones/ffgc').with_source('https://git.example.net/ffgc/dns.git').that_notifies('Service[named]') }
      it { is_expected.to contain_file('/etc/bind/zones/ffgc/.git/hooks/post-merge').with_content(%r{update-zones reload}) }
      it { is_expected.to contain_concat__fragment('ffnord-named-zone-ffgc').with_content("include \"/etc/bind/zones/ffgc/ffgc.conf\";\n") }
      it { is_expected.not_to contain_ffnord__config__field('DNS_ZONE_EXCLUDE_gotham') }

      context 'excluding the community from icvpn-meta' do
        let(:params) { super().merge(exclude_meta: 'gotham') }

        it { is_expected.to contain_concat__fragment('ffnord-field-DNS_ZONE_EXCLUDE_gotham').with_content("DNS_ZONE_EXCLUDE_gotham=gotham\n") }
        it { is_expected.to contain_ffnord__config__field('DNS_ZONE_EXCLUDE_gotham').that_notifies('Exec[ffnord-update-meta]') }
      end
    end
  end
end
