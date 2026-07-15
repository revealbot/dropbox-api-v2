# frozen_string_literal: true

require 'spec_helper'

describe DropboxApiV2::Configuration do
  it 'defaults to the dropbox hosts' do
    config = described_class.new

    expect(config.api_base_url).to eq('https://api.dropboxapi.com/')
    expect(config.content_base_url).to eq('https://content.dropboxapi.com/')
  end

  it 'allows the hosts to be overridden' do
    config = described_class.new
    config.api_base_url = 'https://api.example.com/'
    config.content_base_url = 'https://content.example.com/'

    expect(config.api_base_url).to eq('https://api.example.com/')
    expect(config.content_base_url).to eq('https://content.example.com/')
  end
end
