# frozen_string_literal: true

require 'spec_helper'

describe DropboxApiV2::MediaUrl do
  let(:link) { 'https://www.dropbox.com/scl/fi/mk1mxu9/Vertical-video.MOV?rlkey=abc123&st=xyz789&dl=0' }

  describe '.raw' do
    it 'replaces the dl flag the link comes with' do
      expect(described_class.raw(link))
        .to eq('https://www.dropbox.com/scl/fi/mk1mxu9/Vertical-video.MOV?rlkey=abc123&st=xyz789&raw=1')
    end

    it 'adds the flag to a link without a query' do
      expect(described_class.raw('https://www.dropbox.com/s/abc/file.jpg'))
        .to eq('https://www.dropbox.com/s/abc/file.jpg?raw=1')
    end

    it 'keeps the authorizing params of the link' do
      expect(described_class.raw(link)).to include('rlkey=abc123', 'st=xyz789')
    end

    it 'drops a raw flag the link already has instead of duplicating it' do
      expect(described_class.raw('https://www.dropbox.com/s/abc/file.jpg?raw=1'))
        .to eq('https://www.dropbox.com/s/abc/file.jpg?raw=1')
    end

    # dl wins over raw when both are present
    it 'drops a dl flag so that raw takes effect' do
      expect(described_class.raw('https://www.dropbox.com/s/abc/file.jpg?dl=1')).not_to include('dl=')
    end
  end

  describe '.download' do
    it 'sets the dl flag' do
      expect(described_class.download(link))
        .to eq('https://www.dropbox.com/scl/fi/mk1mxu9/Vertical-video.MOV?rlkey=abc123&st=xyz789&dl=1')
    end

    it 'replaces a raw flag the link comes with' do
      expect(described_class.download('https://www.dropbox.com/s/abc/file.jpg?raw=1'))
        .to eq('https://www.dropbox.com/s/abc/file.jpg?dl=1')
    end
  end
end
