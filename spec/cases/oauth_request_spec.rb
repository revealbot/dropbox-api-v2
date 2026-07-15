# frozen_string_literal: true

require 'spec_helper'

describe DropboxApiV2::OAuthRequest do
  subject { described_class.new('oauth2/token', params) }

  let(:params) { { grant_type: 'refresh_token', refresh_token: 'rt-123', client_id: 'key' } }

  it 'builds the url on the oauth host, not the rpc one' do
    expect(subject.url).to eq('https://api.dropbox.com/oauth2/token')
  end

  # oauth2 is form encoded, unlike every rpc endpoint of the api
  it 'is form encoded' do
    expect(subject.encoding).to eq(:url_encoded)
  end

  it 'sends the params in the body' do
    expect(subject.params).to eq(params)
  end

  it 'needs no access token, the app credentials authorize it' do
    expect(subject.headers).not_to include('Authorization')
  end

  it 'keeps the default headers' do
    expect(subject.headers).to include('User-Agent' => "ruby-dropbox-api-v2/#{DropboxApiV2::VERSION}")
  end

  context 'when the oauth host is configured' do
    after { DropboxApiV2.config.oauth_base_url = DropboxApiV2::Configuration::OAUTH_BASE_URL }

    it 'builds the url on the configured host' do
      DropboxApiV2.config.oauth_base_url = 'https://oauth.example.com'

      expect(described_class.new('oauth2/token').url).to eq('https://oauth.example.com/oauth2/token')
    end
  end
end
