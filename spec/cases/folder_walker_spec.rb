# frozen_string_literal: true

require 'spec_helper'

describe DropboxApiV2::FolderWalker do
  subject { described_class.new(client) }

  # the walker only needs list_folder and list_folder_continue, so no http is involved here
  let(:client) { instance_double(DropboxApiV2::Client) }
  let(:url) { 'https://www.dropbox.com/scl/fo/9xy/Videos?rlkey=abc&dl=0' }

  def collection(entries, cursor: nil, more: false)
    body = { 'entries' => entries, 'cursor' => cursor, 'has_more' => more }
    DropboxApiV2::Collection.new(DropboxApiV2::HTTPResponse.new(200, {}, body))
  end

  def file(name, path)
    { '.tag' => 'file', 'name' => name, 'path_lower' => path }
  end

  def folder(name, path)
    { '.tag' => 'folder', 'name' => name, 'path_lower' => path }
  end

  describe '#entries' do
    context 'when the folder is flat' do
      before do
        allow(client)
          .to receive(:list_folder)
          .with(url, path: '', link_password: nil)
          .and_return(collection([file('a.MOV', '/a.mov'), file('b.jpg', '/b.jpg')]))
      end

      it 'asks for the shared root with an empty path' do
        expect(subject.entries(url).map(&:name)).to eq(['a.MOV', 'b.jpg'])
      end
    end

    context 'when the listing is spread over pages' do
      before do
        allow(client)
          .to receive(:list_folder)
          .with(url, path: '', link_password: nil)
          .and_return(collection([file('a.MOV', '/a.mov')], cursor: 'cursor1', more: true))

        allow(client)
          .to receive(:list_folder_continue)
          .with('cursor1')
          .and_return(collection([file('b.jpg', '/b.jpg')], cursor: 'cursor2', more: true))

        allow(client)
          .to receive(:list_folder_continue)
          .with('cursor2')
          .and_return(collection([file('c.png', '/c.png')]))
      end

      it 'follows the cursor until has_more is false' do
        expect(subject.entries(url).map(&:name)).to eq(['a.MOV', 'b.jpg', 'c.png'])
      end
    end

    context 'when the folder has nested folders' do
      before do
        allow(client)
          .to receive(:list_folder)
          .with(url, path: '', link_password: nil)
          .and_return(collection([file('a.MOV', '/a.mov'), folder('Nested', '/nested')]))

        allow(client)
          .to receive(:list_folder)
          .with(url, path: '/nested', link_password: nil)
          .and_return(collection([file('b.jpg', '/nested/b.jpg'), folder('Deep', '/nested/deep')]))

        allow(client)
          .to receive(:list_folder)
          .with(url, path: '/nested/deep', link_password: nil)
          .and_return(collection([file('c.png', '/nested/deep/c.png')]))
      end

      it 'walks nested folders with the path of the entry' do
        expect(subject.entries(url).map(&:name)).to eq(['a.MOV', 'Nested', 'b.jpg', 'Deep', 'c.png'])
      end

      it 'does not descend when recursive is false' do
        expect(subject.entries(url, recursive: false).map(&:name)).to eq(['a.MOV', 'Nested'])
        expect(client).not_to have_received(:list_folder).with(url, path: '/nested', link_password: nil)
      end

      it 'starts from the given path' do
        expect(subject.entries(url, path: '/nested/deep').map(&:name)).to eq(['c.png'])
      end
    end

    context 'when the link is password protected' do
      before do
        allow(client)
          .to receive(:list_folder)
          .with(url, path: '', link_password: 'secret')
          .and_return(collection([file('a.MOV', '/a.mov')]))
      end

      it 'passes the password down to the client' do
        expect(subject.entries(url, link_password: 'secret').map(&:name)).to eq(['a.MOV'])
      end
    end
  end

  describe '#files' do
    before do
      allow(client)
        .to receive(:list_folder)
        .with(url, path: '', link_password: nil)
        .and_return(
          collection(
            [
              file('a.MOV', '/a.mov'),
              folder('Nested', '/nested'),
              { '.tag' => 'deleted', 'name' => 'gone.jpg', 'path_lower' => '/gone.jpg' }
            ]
          )
        )

      allow(client)
        .to receive(:list_folder)
        .with(url, path: '/nested', link_password: nil)
        .and_return(collection([file('b.jpg', '/nested/b.jpg')]))
    end

    it 'keeps files only, dropping folders and deleted entries' do
      expect(subject.files(url).map(&:name)).to eq(['a.MOV', 'b.jpg'])
      expect(subject.files(url)).to all(be_a(DropboxApiV2::FileEntry))
    end
  end
end
