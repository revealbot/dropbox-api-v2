# frozen_string_literal: true

require 'spec_helper'

describe DropboxApiV2::Thumbnail do
  it 'exposes the body and the format' do
    thumbnail = described_class.new('the bytes', 'jpeg')

    expect(thumbnail.body).to eq('the bytes')
    expect(thumbnail.format).to eq('jpeg')
  end

  describe '#type' do
    it 'is the mime type of the requested format' do
      expect(described_class.new('x', 'jpeg').type).to eq('image/jpeg')
      expect(described_class.new('x', 'png').type).to eq('image/png')
    end

    it 'falls back to octet-stream for an unknown format' do
      expect(described_class.new('x', 'webp').type).to eq('application/octet-stream')
    end
  end
end
