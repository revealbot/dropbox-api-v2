# frozen_string_literal: true

require 'spec_helper'
require 'webmock/rspec'

describe DropboxApiV2 do
  let(:token) { SecureRandom.hex }
  let(:client) { DropboxApiV2::Client.new(token) }
  let(:link) { 'https://www.dropbox.com/scl/fi/mk1mxu9/Vertical-video.MOV?rlkey=abc&dl=0' }
  let(:metadata_url) { 'https://api.dropboxapi.com/2/sharing/get_shared_link_metadata' }

  describe '.configure' do
    after { described_class.config.api_base_url = DropboxApiV2::Configuration::API_BASE_URL }

    it 'yields the config' do
      described_class.configure { |c| c.api_base_url = 'https://api.example.com/' }

      expect(described_class.config.api_base_url).to eq('https://api.example.com/')
    end
  end

  describe '.config' do
    it 'memoizes a configuration' do
      expect(described_class.config).to be_a(DropboxApiV2::Configuration)
      expect(described_class.config).to equal(described_class.config)
    end
  end

  describe '.make_request' do
    it 'sends the params as a json body and parses the response' do
      stub = stub_request(:post, metadata_url)
             .with(
               body: { url: link },
               headers: { 'Authorization' => "Bearer #{token}", 'Content-Type' => 'application/json' }
             )
             .to_return(
               status: 200,
               body: { '.tag' => 'file', 'name' => 'Vertical-video.MOV', 'url' => link }.to_json,
               headers: { 'Content-Type' => 'application/json', 'X-Dropbox-Request-Id' => '9f2c1a' }
             )

      entry = client.shared_link_metadata(link)

      expect(entry).to be_a(DropboxApiV2::FileEntry)
      expect(entry.raw_url).to eq('https://www.dropbox.com/scl/fi/mk1mxu9/Vertical-video.MOV?rlkey=abc&raw=1')
      expect(stub).to have_been_requested
    end

    it 'raises through the error middleware' do
      body = { 'error_summary' => 'shared_link_not_found/.', 'error' => { '.tag' => 'shared_link_not_found' } }

      stub_request(:post, metadata_url).to_return(
        status: 409,
        body: body.to_json,
        headers: { 'Content-Type' => 'application/json', 'X-Dropbox-Request-Id' => '9f2c1a' }
      )

      expect { client.shared_link_metadata(link) }
        .to raise_error(DropboxApiV2::SharedLinkNotFoundError) do |error|
          expect(error.tag).to eq('shared_link_not_found')
          expect(error.request_id).to eq('9f2c1a')
        end
    end

    # the oauth2 token endpoint takes a form encoded body, not json like the rpc ones
    context 'when refreshing a token' do
      before do
        described_class.configure do |c|
          c.app_key = 'app-key'
          c.app_secret = 'app-secret'
        end
      end

      after do
        described_class.config.app_key = nil
        described_class.config.app_secret = nil
      end

      it 'sends the request form encoded and parses the token out' do
        stub = stub_request(:post, 'https://api.dropbox.com/oauth2/token')
               .with(
                 body: {
                   'grant_type' => 'refresh_token',
                   'refresh_token' => 'rt-123',
                   'client_id' => 'app-key',
                   'client_secret' => 'app-secret'
                 },
                 headers: { 'Content-Type' => 'application/x-www-form-urlencoded' }
               )
               .to_return(
                 status: 200,
                 body: { 'access_token' => 'sl.new-token', 'expires_in' => 14_400 }.to_json,
                 headers: { 'Content-Type' => 'application/json' }
               )

        token = client.refresh_token('rt-123')

        expect(token.access_token).to eq('sl.new-token')
        expect(token.expires_in).to eq(14_400)
        expect(stub).to have_been_requested
      end

      it 'raises when the refresh token is revoked' do
        body = { 'error' => 'invalid_grant', 'error_description' => 'refresh token is invalid or revoked' }

        stub_request(:post, 'https://api.dropbox.com/oauth2/token').to_return(
          status: 400,
          body: body.to_json,
          headers: { 'Content-Type' => 'application/json' }
        )

        expect { client.refresh_token('rt-123') }
          .to raise_error(DropboxApiV2::BadInputError) do |error|
            expect(error.tag).to eq('invalid_grant')
          end
      end
    end

    # download endpoints answer with bytes and want their args in a header
    it 'sends a content request with an empty body and returns the raw body' do
      stub = stub_request(:post, 'https://content.dropboxapi.com/2/sharing/get_shared_link_file')
             .with(headers: { 'Dropbox-API-Arg' => { url: link }.to_json })
             .to_return(
               status: 200,
               body: 'the bytes',
               headers: { 'Content-Type' => 'application/octet-stream' }
             )

      expect(client.shared_link_file(link)).to eq('the bytes')
      expect(stub).to have_been_requested
    end

    # a thumbnail is bytes too, the json response middleware must leave the binary body alone
    it 'returns a thumbnail as bytes with a content type' do
      arg = {
        resource: { '.tag' => 'link', 'url' => link },
        format: 'jpeg', size: 'w640h480', mode: 'strict'
      }
      stub = stub_request(:post, 'https://content.dropboxapi.com/2/files/get_thumbnail_v2')
             .with(headers: { 'Dropbox-API-Arg' => arg.to_json })
             .to_return(
               status: 200,
               body: "\xFF\xD8\xFFbinary-jpeg-bytes",
               headers: { 'Content-Type' => 'application/octet-stream' }
             )

      thumbnail = client.thumbnail_for_url(link)

      expect(thumbnail.body).to eq("\xFF\xD8\xFFbinary-jpeg-bytes")
      expect(thumbnail.type).to eq('image/jpeg')
      expect(stub).to have_been_requested
    end
  end
end
