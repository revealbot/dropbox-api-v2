# frozen_string_literal: true

require 'spec_helper'

describe DropboxApiV2::HTTPRequest do
  it 'builds the url on the rpc host' do
    request = described_class.new('2/sharing/get_shared_link_metadata')

    expect(request.url).to eq('https://api.dropboxapi.com/2/sharing/get_shared_link_metadata')
  end

  it 'omits nil params, Dropbox rejects nulls for optional fields' do
    request = described_class.new(
      '2/sharing/get_shared_link_metadata',
      { url: 'https://www.dropbox.com/scl/fi/mk1', path: nil, link_password: nil }
    )

    expect(request.params).to eq({ url: 'https://www.dropbox.com/scl/fi/mk1' })
  end

  it 'keeps an empty path, it addresses the shared root' do
    request = described_class.new('2/files/list_folder', { path: '' })

    expect(request.params).to eq({ path: '' })
  end

  # rpc endpoints take json, the request tells make_request how to encode its body
  it 'is json encoded' do
    expect(described_class.new('2/files/list_folder').encoding).to eq(:json)
  end

  it 'adds the default headers to the given ones' do
    request = described_class.new('2/files/list_folder', {}, 'Authorization' => 'Bearer token')

    expect(request.headers).to eq(
      'Authorization' => 'Bearer token',
      'Accept' => 'application/json',
      'User-Agent' => "ruby-dropbox-api-v2/#{DropboxApiV2::VERSION}"
    )
  end

  # the headers carry the access token, the oauth params the app secret
  it 'shows the path but no params or headers when inspected' do
    request = described_class.new('oauth2/token', { client_secret: 'app-secret' }, 'Authorization' => 'Bearer token')

    expect(request.inspect).to include('oauth2/token')
    expect(request.inspect).not_to include('app-secret', 'Bearer token')
  end

  context 'when the base url is configured' do
    after { DropboxApiV2.config.api_base_url = DropboxApiV2::Configuration::API_BASE_URL }

    it 'builds the url on the configured host' do
      DropboxApiV2.config.api_base_url = 'https://api.example.com/'

      expect(described_class.new('2/files/list_folder').url).to eq('https://api.example.com/2/files/list_folder')
    end
  end
end
