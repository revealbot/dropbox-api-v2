# frozen_string_literal: true

require 'spec_helper'

describe DropboxApiV2::Collection do
  subject { described_class.new(response) }

  let(:response) { DropboxApiV2::HTTPResponse.new(200, {}, body) }
  let(:body) do
    {
      'entries' => [
        { '.tag' => 'file', 'name' => 'clip.MOV', 'path_lower' => '/clip.mov' },
        { '.tag' => 'folder', 'name' => 'Nested', 'path_lower' => '/nested' }
      ],
      'cursor' => 'AAHHkQ1kVOA',
      'has_more' => true
    }
  end

  it 'behaves like an array of entries' do
    expect(subject).to be_a(Array)
    expect(subject.size).to eq(2)
    expect(subject.map(&:name)).to eq(['clip.MOV', 'Nested'])
  end

  it 'builds an entry class per tag' do
    expect(subject.first).to be_a(DropboxApiV2::FileEntry)
    expect(subject.last).to be_a(DropboxApiV2::FolderEntry)
  end

  it 'exposes the paging state' do
    expect(subject.cursor).to eq('AAHHkQ1kVOA')
    expect(subject).to be_more
  end

  context 'when the last page is returned' do
    let(:body) { { 'entries' => [], 'cursor' => 'AAHHkQ1kVOA', 'has_more' => false } }

    it 'is empty and has no more pages' do
      expect(subject).to be_empty
      expect(subject).not_to be_more
    end
  end

  context 'when the body has no paging fields' do
    let(:body) { { 'entries' => [] } }

    it 'defaults to no more pages' do
      expect(subject.cursor).to be_nil
      expect(subject).not_to be_more
    end
  end
end
