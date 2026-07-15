# frozen_string_literal: true

require 'spec_helper'

describe DropboxApiV2::Entry do
  describe '.build' do
    it 'builds a FileEntry for a file tag' do
      entry = described_class.build('.tag' => 'file', 'name' => 'clip.MOV')

      expect(entry).to be_a(DropboxApiV2::FileEntry)
      expect(entry).to be_file
      expect(entry).not_to be_folder
    end

    it 'builds a FolderEntry for a folder tag' do
      entry = described_class.build('.tag' => 'folder', 'name' => 'Videos')

      expect(entry).to be_a(DropboxApiV2::FolderEntry)
      expect(entry).to be_folder
      expect(entry).not_to be_file
    end

    it 'builds a DeletedEntry for a deleted tag' do
      entry = described_class.build('.tag' => 'deleted', 'name' => 'gone.jpg')

      expect(entry).to be_a(DropboxApiV2::DeletedEntry)
      expect(entry).to be_deleted
    end

    it 'falls back to a plain Entry for an unknown tag' do
      entry = described_class.build('.tag' => 'something_new')

      expect(entry.class).to eq(described_class)
      expect(entry).not_to be_file
      expect(entry).not_to be_folder
    end
  end

  describe 'common fields' do
    subject { described_class.build(data) }

    let(:data) do
      {
        '.tag' => 'file',
        'id' => 'id:a4ayc_80_OEAAAAAAAAAXw',
        'name' => 'Vertical-Video.MOV',
        'path_lower' => '/subfolder/vertical-video.mov',
        'path_display' => '/Subfolder/Vertical-Video.MOV'
      }
    end

    it 'exposes the metadata fields' do
      expect(subject.tag).to eq('file')
      expect(subject.id).to eq('id:a4ayc_80_OEAAAAAAAAAXw')
      expect(subject.name).to eq('Vertical-Video.MOV')
    end

    it 'keeps both paths, case folded for the api and original for display' do
      expect(subject.path_lower).to eq('/subfolder/vertical-video.mov')
      expect(subject.path_display).to eq('/Subfolder/Vertical-Video.MOV')
    end

    it 'reads any raw field through []' do
      expect(subject['name']).to eq('Vertical-Video.MOV')
    end
  end

  describe '#raw_url' do
    it 'derives a direct content url from the shared link' do
      entry = described_class.build(
        '.tag' => 'file',
        'url' => 'https://www.dropbox.com/scl/fi/mk1/clip.MOV?rlkey=abc&dl=0'
      )

      expect(entry.raw_url).to eq('https://www.dropbox.com/scl/fi/mk1/clip.MOV?rlkey=abc&raw=1')
      expect(entry.download_url).to eq('https://www.dropbox.com/scl/fi/mk1/clip.MOV?rlkey=abc&dl=1')
    end

    # entries of a folder listing carry no url, only shared link metadata does
    it 'is nil when the entry has no url' do
      entry = described_class.build('.tag' => 'file', 'name' => 'clip.MOV')

      expect(entry.raw_url).to be_nil
      expect(entry.download_url).to be_nil
    end
  end

  describe DropboxApiV2::FileEntry do
    subject do
      DropboxApiV2::Entry.build(
        '.tag' => 'file',
        'size' => 7212,
        'rev' => '015d1f5b23d0000',
        'content_hash' => 'e3b0c44298fc1c14',
        'client_modified' => '2026-07-01T10:00:00Z',
        'server_modified' => '2026-07-01T10:05:00Z'
      )
    end

    it 'exposes the file specific fields' do
      expect(subject.size).to eq(7212)
      expect(subject.rev).to eq('015d1f5b23d0000')
      expect(subject.content_hash).to eq('e3b0c44298fc1c14')
      expect(subject.client_modified).to eq('2026-07-01T10:00:00Z')
      expect(subject.server_modified).to eq('2026-07-01T10:05:00Z')
    end
  end

  describe DropboxApiV2::FolderEntry do
    it 'exposes the shared folder id' do
      entry = DropboxApiV2::Entry.build('.tag' => 'folder', 'shared_folder_id' => '84528192421')

      expect(entry.shared_folder_id).to eq('84528192421')
    end
  end
end
