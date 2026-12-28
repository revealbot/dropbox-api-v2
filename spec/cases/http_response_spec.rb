# frozen_string_literal: true

require 'spec_helper'

describe DropboxApiV2::HTTPResponse do
  it 'exposes the status, headers and body' do
    response = described_class.new(200, { 'content-type' => 'application/json' }, { 'name' => 'clip.MOV' })

    expect(response.status).to eq(200)
    expect(response.headers).to eq('content-type' => 'application/json')
    expect(response.parsed_body).to eq('name' => 'clip.MOV')
  end

  it 'picks the request id out of the headers' do
    response = described_class.new(200, { 'x-dropbox-request-id' => '9f2c1a' }, {})

    expect(response.request_id).to eq('9f2c1a')
  end

  it 'has no request id when the header is missing' do
    expect(described_class.new(200, {}, {}).request_id).to be_nil
  end

  it 'tolerates missing headers' do
    response = described_class.new(200, nil, {})

    expect(response.headers).to eq({})
    expect(response.request_id).to be_nil
  end

  # content endpoints answer with the bytes of the file instead of json
  it 'keeps a raw body as is' do
    expect(described_class.new(200, {}, 'raw bytes').parsed_body).to eq('raw bytes')
  end

  # the body of a token refresh carries the new access token
  it 'shows the status and the request id but no body or headers when inspected' do
    headers = { 'x-dropbox-request-id' => 'abc123', 'set-cookie' => 'session-value' }
    response = described_class.new(200, headers, 'access_token' => 'sl.new-token')

    expect(response.inspect).to include('200', 'abc123')
    expect(response.inspect).not_to include('sl.new-token')
    expect(response.inspect).not_to include('session-value')
  end
end
