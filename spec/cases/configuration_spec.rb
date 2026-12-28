# frozen_string_literal: true

require 'spec_helper'

describe DropboxApiV2::Configuration do
  it 'defaults to the dropbox hosts' do
    config = described_class.new

    expect(config.api_base_url).to eq('https://api.dropboxapi.com/')
    expect(config.content_base_url).to eq('https://content.dropboxapi.com/')
    expect(config.oauth_base_url).to eq('https://api.dropbox.com')
  end

  it 'allows the hosts to be overridden' do
    config = described_class.new
    config.api_base_url = 'https://api.example.com/'
    config.content_base_url = 'https://content.example.com/'
    config.oauth_base_url = 'https://oauth.example.com'

    expect(config.api_base_url).to eq('https://api.example.com/')
    expect(config.content_base_url).to eq('https://content.example.com/')
    expect(config.oauth_base_url).to eq('https://oauth.example.com')
  end

  # only the oauth2 token exchange needs them, the shared link endpoints use an access token
  it 'has no app credentials by default' do
    config = described_class.new

    expect(config.app_key).to be_nil
    expect(config.app_secret).to be_nil
  end

  it 'allows the app credentials to be set' do
    config = described_class.new
    config.app_key = 'key'
    config.app_secret = 'secret'

    expect(config.app_key).to eq('key')
    expect(config.app_secret).to eq('secret')
  end

  it 'does not show the app secret when inspected' do
    config = described_class.new
    config.app_secret = 'app-secret-value'

    expect(config.inspect).to include('https://api.dropboxapi.com/')
    expect(config.inspect).not_to include('app-secret-value')
  end
end
