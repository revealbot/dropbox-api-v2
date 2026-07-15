# frozen_string_literal: true

require 'spec_helper'

describe DropboxApiV2::ContentRequest do
  subject { described_class.new('2/sharing/get_shared_link_file', params, 'Authorization' => 'Bearer token') }

  let(:params) { { url: 'https://www.dropbox.com/scl/fo/9xy', path: '/clip.MOV', link_password: nil } }

  it 'builds the url on the content host, not the rpc one' do
    expect(subject.url).to eq('https://content.dropboxapi.com/2/sharing/get_shared_link_file')
  end

  # download endpoints must be called with an empty body
  it 'sends no params in the body' do
    expect(subject.params).to be_nil
  end

  it 'moves the params into the arg header, dropping nils' do
    expect(JSON.parse(subject.headers['Dropbox-API-Arg']))
      .to eq('url' => 'https://www.dropbox.com/scl/fo/9xy', 'path' => '/clip.MOV')
  end

  it 'keeps the default headers' do
    expect(subject.headers).to include(
      'Authorization' => 'Bearer token',
      'Accept' => 'application/json',
      'User-Agent' => "ruby-dropbox-api-v2/#{DropboxApiV2::VERSION}"
    )
  end

  context 'when a param has non ascii characters' do
    let(:params) { { url: 'https://www.dropbox.com/scl/fo/9xy', path: '/Видео/клип.MOV' } }

    it 'escapes them, the header has to stay ascii only' do
      arg = subject.headers['Dropbox-API-Arg']

      # \uXXXX escaped rather than dropped, and Dropbox decodes it back
      expect(arg).to be_ascii_only
      expect(JSON.parse(arg)['path']).to eq('/Видео/клип.MOV')
    end
  end
end
