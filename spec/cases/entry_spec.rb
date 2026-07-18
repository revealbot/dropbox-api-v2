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

    describe '#type' do
      it 'is guessed from the name' do
        video = DropboxApiV2::Entry.build('.tag' => 'file', 'name' => 'clip.MOV')
        image = DropboxApiV2::Entry.build('.tag' => 'file', 'name' => 'poster.png')

        expect(video.type).to eq('video')
        expect(image.type).to eq('image')
      end
    end

    describe '#media_url' do
      # a file shared link already carries its url
      it 'defaults to the raw url of the shared link' do
        entry = DropboxApiV2::Entry.build(
          '.tag' => 'file',
          'url' => 'https://www.dropbox.com/scl/fi/mk1/clip.MOV?rlkey=abc&dl=0'
        )

        expect(entry.media_url).to eq('https://www.dropbox.com/scl/fi/mk1/clip.MOV?rlkey=abc&raw=1')
      end

      # a folder listing has no url, so it is resolved and set from outside
      it 'can be set, which wins over the derived one' do
        entry = DropboxApiV2::Entry.build('.tag' => 'file', 'name' => 'clip.MOV', 'path_lower' => '/clip.mov')
        entry.media_url = 'https://www.dropbox.com/scl/fi/zz/clip.MOV?rlkey=def&raw=1'

        expect(entry.media_url).to eq('https://www.dropbox.com/scl/fi/zz/clip.MOV?rlkey=def&raw=1')
      end

      it 'is nil when the entry has neither a url nor a set one' do
        expect(DropboxApiV2::Entry.build('.tag' => 'file', 'name' => 'clip.MOV').media_url).to be_nil
      end
    end

    describe '#to_h' do
      subject do
        entry = DropboxApiV2::Entry.build(
          '.tag' => 'file',
          'id' => 'id:a4ayc',
          'name' => 'Vertical-Video.MOV',
          'path_lower' => '/vertical-video.mov',
          'size' => 7212
        )
        entry.media_url = 'https://www.dropbox.com/scl/fi/zz/x?rlkey=def&raw=1'
        entry
      end

      it 'is the id, media url, type, name and size' do
        expect(subject.to_h).to eq(
          id: 'id:a4ayc',
          media_url: 'https://www.dropbox.com/scl/fi/zz/x?rlkey=def&raw=1',
          type: 'video',
          name: 'Vertical-Video.MOV',
          size: 7212
        )
      end
    end
  end

  describe DropboxApiV2::FolderEntry do
    it 'exposes the shared folder id' do
      entry = DropboxApiV2::Entry.build('.tag' => 'folder', 'shared_folder_id' => '84528192421')

      expect(entry.shared_folder_id).to eq('84528192421')
    end

    it 'is always of type folder' do
      expect(DropboxApiV2::Entry.build('.tag' => 'folder', 'name' => 'Videos').type).to eq('folder')
    end

    describe '#to_h' do
      subject { DropboxApiV2::Entry.build('.tag' => 'folder', 'id' => 'id:fold', 'name' => 'Creatives') }

      it 'has no files until they are set' do
        expect(subject.files).to eq([])
        expect(subject.to_h).to eq(id: 'id:fold', name: 'Creatives', type: 'folder', files: [])
      end

      it 'is the id, name, type and the files as hashes' do
        file = DropboxApiV2::Entry.build('.tag' => 'file', 'id' => 'id:a', 'name' => 'a.MOV', 'size' => 10)
        file.media_url = 'https://dropbox.com/a?raw=1'
        subject.files = [file]

        expect(subject.to_h).to eq(
          id: 'id:fold',
          name: 'Creatives',
          type: 'folder',
          files: [
            { id: 'id:a', media_url: 'https://dropbox.com/a?raw=1', type: 'video', name: 'a.MOV', size: 10 }
          ]
        )
      end
    end
  end
end
