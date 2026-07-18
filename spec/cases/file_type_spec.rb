# frozen_string_literal: true

require 'spec_helper'

describe DropboxApiV2::FileType do
  describe '.of' do
    it 'classifies images by extension' do
      expect(described_class.of('poster.jpg')).to eq('image')
      expect(described_class.of('logo.png')).to eq('image')
      expect(described_class.of('animation.gif')).to eq('image')
      expect(described_class.of('photo.heic')).to eq('image')
    end

    it 'classifies videos by extension' do
      expect(described_class.of('clip.mp4')).to eq('video')
      expect(described_class.of('reel.mov')).to eq('video')
      expect(described_class.of('promo.webm')).to eq('video')
    end

    # Dropbox names keep their original casing, and paths are case insensitive anyway
    it 'ignores the case of the extension' do
      expect(described_class.of('Vertical-Video.MOV')).to eq('video')
      expect(described_class.of('BANNER.PNG')).to eq('image')
    end

    it 'reads the extension of a dotted name' do
      expect(described_class.of('my.brand.2026.final.mp4')).to eq('video')
    end

    it 'falls back to other for anything else' do
      expect(described_class.of('brief.pdf')).to eq('other')
      expect(described_class.of('data.csv')).to eq('other')
    end

    it 'is other when there is no extension' do
      expect(described_class.of('README')).to eq('other')
    end

    it 'is other for a blank name' do
      expect(described_class.of('')).to eq('other')
      expect(described_class.of(nil)).to eq('other')
    end
  end
end
