# frozen_string_literal: true

require 'spec_helper'

describe DropboxApiV2::Client do
  subject { described_class.new(token) }

  let(:token) { SecureRandom.hex }
  let(:file_link) { 'https://www.dropbox.com/scl/fi/mk1mxu9/Vertical-video.MOV?rlkey=abc&dl=0' }
  let(:folder_link) { 'https://www.dropbox.com/scl/fo/9xy/Videos?rlkey=abc&dl=0' }

  def response(body)
    DropboxApiV2::HTTPResponse.new(200, {}, body)
  end

  describe '#inspect' do
    it 'does not show the access token' do
      expect(subject.inspect).not_to include(token)
    end
  end

  describe '#shared_link_metadata' do
    it 'posts the link and builds an entry of the matching tag' do
      expect(DropboxApiV2).to receive(:make_request) do |request|
        expect(request.url).to eq('https://api.dropboxapi.com/2/sharing/get_shared_link_metadata')
        expect(request.params).to eq(url: file_link)
        expect(request.headers['Authorization']).to eq("Bearer #{token}")

        response('.tag' => 'file', 'name' => 'Vertical-video.MOV')
      end

      entry = subject.shared_link_metadata(file_link)

      expect(entry).to be_a(DropboxApiV2::FileEntry)
      expect(entry.name).to eq('Vertical-video.MOV')
    end

    it 'sends the path of a file nested under a folder link' do
      expect(DropboxApiV2).to receive(:make_request) do |request|
        expect(request.params).to eq(url: folder_link, path: '/subfolder/clip.mov')

        response('.tag' => 'file', 'name' => 'clip.MOV')
      end

      subject.shared_link_metadata(folder_link, path: '/subfolder/clip.mov')
    end

    it 'sends the password of a protected link' do
      expect(DropboxApiV2).to receive(:make_request) do |request|
        expect(request.params).to eq(url: file_link, link_password: 'secret')

        response('.tag' => 'file')
      end

      subject.shared_link_metadata(file_link, link_password: 'secret')
    end
  end

  describe '#list_folder' do
    it 'asks for the shared root with an empty path, not a slash' do
      expect(DropboxApiV2).to receive(:make_request) do |request|
        expect(request.url).to eq('https://api.dropboxapi.com/2/files/list_folder')
        expect(request.params).to eq(path: '', shared_link: { url: folder_link })

        response('entries' => [{ '.tag' => 'file', 'name' => 'clip.MOV' }], 'has_more' => false)
      end

      collection = subject.list_folder(folder_link)

      expect(collection.map(&:name)).to eq(['clip.MOV'])
    end

    it 'nests the password inside shared_link' do
      expect(DropboxApiV2).to receive(:make_request) do |request|
        expect(request.params).to eq(path: '', shared_link: { url: folder_link, link_password: 'secret' })

        response('entries' => [])
      end

      subject.list_folder(folder_link, link_password: 'secret')
    end

    it 'passes extra params through' do
      expect(DropboxApiV2).to receive(:make_request) do |request|
        expect(request.params).to include(limit: 100, path: '/subfolder')

        response('entries' => [])
      end

      subject.list_folder(folder_link, path: '/subfolder', limit: 100)
    end
  end

  describe '#list_folder_continue' do
    it 'posts the cursor' do
      expect(DropboxApiV2).to receive(:make_request) do |request|
        expect(request.url).to eq('https://api.dropboxapi.com/2/files/list_folder/continue')
        expect(request.params).to eq(cursor: 'AAHHkQ1kVOA')

        response('entries' => [], 'has_more' => false)
      end

      subject.list_folder_continue('AAHHkQ1kVOA')
    end
  end

  describe '#media_url' do
    it 'turns the metadata of a shared file into a direct content url' do
      allow(DropboxApiV2)
        .to receive(:make_request)
        .and_return(response('.tag' => 'file', 'url' => file_link))

      expect(subject.media_url(file_link))
        .to eq('https://www.dropbox.com/scl/fi/mk1mxu9/Vertical-video.MOV?rlkey=abc&raw=1')
    end

    # a folder listing carries no url, so the file has to be asked for by path
    it 'asks for a nested file by path against the folder link' do
      expect(DropboxApiV2).to receive(:make_request) do |request|
        expect(request.params).to eq(url: folder_link, path: '/subfolder/clip.mov')

        response('.tag' => 'file', 'url' => 'https://www.dropbox.com/scl/fi/zz/clip.MOV?rlkey=def&dl=0')
      end

      expect(subject.media_url(folder_link, path: '/subfolder/clip.mov'))
        .to eq('https://www.dropbox.com/scl/fi/zz/clip.MOV?rlkey=def&raw=1')
    end
  end

  describe '#temporary_link' do
    let(:temp_link) { 'https://dl.dropboxusercontent.com/apitl/1/abc/clip.MOV' }

    it 'posts the file id and returns the direct download link' do
      expect(DropboxApiV2).to receive(:make_request) do |request|
        expect(request.url).to eq('https://api.dropboxapi.com/2/files/get_temporary_link')
        expect(request.params).to eq(path: 'id:a4ayc_80_OEAAAAAAAAAXw')
        expect(request.headers['Authorization']).to eq("Bearer #{token}")

        response('metadata' => { '.tag' => 'file', 'name' => 'clip.MOV' }, 'link' => temp_link)
      end

      expect(subject.temporary_link('id:a4ayc_80_OEAAAAAAAAAXw')).to eq(temp_link)
    end
  end

  describe '#folder' do
    let(:walker) { instance_double(DropboxApiV2::FolderWalker) }

    subject { described_class.new(token, walker: walker) }

    let(:folder_meta) do
      DropboxApiV2::Entry.build('.tag' => 'folder', 'id' => 'id:fold', 'name' => 'Creatives')
    end
    # walker.files already returns a flat, recursive list, so a nested file arrives here too
    let(:top_file) do
      DropboxApiV2::Entry.build(
        '.tag' => 'file', 'id' => 'id:a', 'name' => 'a.MOV', 'path_lower' => '/a.mov', 'size' => 120
      )
    end
    let(:nested_file) do
      DropboxApiV2::Entry.build(
        '.tag' => 'file', 'id' => 'id:b', 'name' => 'b.jpg', 'path_lower' => '/sub/b.jpg', 'size' => 33
      )
    end

    before do
      allow(subject)
        .to receive(:shared_link_metadata)
        .with(folder_link, link_password: nil)
        .and_return(folder_meta)

      allow(walker)
        .to receive(:files)
        .with(folder_link, path: '', recursive: true, link_password: nil)
        .and_return([top_file, nested_file])

      allow(subject).to receive(:media_url).with(folder_link, path: '/a.mov', link_password: nil)
                                           .and_return('https://dropbox.com/a?raw=1')
      allow(subject).to receive(:media_url).with(folder_link, path: '/sub/b.jpg', link_password: nil)
                                           .and_return('https://dropbox.com/b?raw=1')
    end

    it 'assembles the folder, its files flat and each with a resolved media url' do
      expect(subject.folder(folder_link).to_h).to eq(
        id: 'id:fold',
        name: 'Creatives',
        type: 'folder',
        files: [
          { id: 'id:a', media_url: 'https://dropbox.com/a?raw=1', type: 'video', name: 'a.MOV', size: 120 },
          { id: 'id:b', media_url: 'https://dropbox.com/b?raw=1', type: 'image', name: 'b.jpg', size: 33 }
        ]
      )
    end

    it 'passes the link password down to every call' do
      allow(subject).to receive(:shared_link_metadata)
        .with(folder_link, link_password: 'secret').and_return(folder_meta)
      allow(walker).to receive(:files)
        .with(folder_link, path: '', recursive: true, link_password: 'secret')
        .and_return([top_file])
      allow(subject).to receive(:media_url)
        .with(folder_link, path: '/a.mov', link_password: 'secret')
        .and_return('https://dropbox.com/a?raw=1')

      expect(subject.folder(folder_link, link_password: 'secret').files).to eq([top_file])
    end

    it 'refuses a link that is not a folder' do
      allow(subject).to receive(:shared_link_metadata)
        .with(file_link, link_password: nil)
        .and_return(DropboxApiV2::Entry.build('.tag' => 'file', 'name' => 'clip.MOV'))

      expect { subject.folder(file_link) }.to raise_error(ArgumentError, /not a folder link/)
    end

    # the rlkey of a shared link gives access to the file
    it 'keeps the link out of the error message' do
      allow(subject).to receive(:shared_link_metadata)
        .and_return(DropboxApiV2::Entry.build('.tag' => 'file', 'name' => 'clip.MOV'))

      expect { subject.folder(file_link) }.to raise_error(ArgumentError) do |error|
        expect(error.message).not_to include('rlkey')
      end
    end
  end

  describe '#shared_link_file' do
    it 'calls the content host and returns the raw bytes' do
      expect(DropboxApiV2).to receive(:make_request) do |request|
        expect(request).to be_a(DropboxApiV2::ContentRequest)
        expect(request.url).to eq('https://content.dropboxapi.com/2/sharing/get_shared_link_file')
        expect(request.params).to be_nil
        expect(JSON.parse(request.headers['Dropbox-API-Arg'])).to eq('url' => file_link)

        response('raw bytes')
      end

      expect(subject.shared_link_file(file_link)).to eq('raw bytes')
    end
  end

  describe '#thumbnail_for_id' do
    it 'requests the content host by a path resource and returns bytes with a type' do
      expect(DropboxApiV2).to receive(:make_request) do |request|
        expect(request).to be_a(DropboxApiV2::ContentRequest)
        expect(request.url).to eq('https://content.dropboxapi.com/2/files/get_thumbnail_v2')
        expect(request.params).to be_nil
        expect(JSON.parse(request.headers['Dropbox-API-Arg'])).to eq(
          'resource' => { '.tag' => 'path', 'path' => 'id:abc' },
          'format' => 'jpeg', 'size' => 'w640h480', 'mode' => 'strict'
        )

        response('the bytes')
      end

      thumbnail = subject.thumbnail_for_id('id:abc')

      expect(thumbnail).to be_a(DropboxApiV2::Thumbnail)
      expect(thumbnail.body).to eq('the bytes')
      expect(thumbnail.type).to eq('image/jpeg')
    end

    it 'honours the requested format and size' do
      expect(DropboxApiV2).to receive(:make_request) do |request|
        expect(JSON.parse(request.headers['Dropbox-API-Arg'])).to include('format' => 'png', 'size' => 'w256h256')

        response('the bytes')
      end

      expect(subject.thumbnail_for_id('id:abc', format: 'png', size: 'w256h256').type).to eq('image/png')
    end
  end

  describe '#thumbnail_for_url' do
    it 'requests the content host by a link resource' do
      expect(DropboxApiV2).to receive(:make_request) do |request|
        expect(JSON.parse(request.headers['Dropbox-API-Arg'])['resource'])
          .to eq('.tag' => 'link', 'url' => file_link)

        response('the bytes')
      end

      expect(subject.thumbnail_for_url(file_link).body).to eq('the bytes')
    end

    it 'includes the nested path and the link password when given' do
      expect(DropboxApiV2).to receive(:make_request) do |request|
        expect(JSON.parse(request.headers['Dropbox-API-Arg'])['resource']).to eq(
          '.tag' => 'link', 'url' => folder_link, 'path' => '/sub/clip.mov', 'password' => 'secret'
        )

        response('the bytes')
      end

      subject.thumbnail_for_url(folder_link, path: '/sub/clip.mov', link_password: 'secret')
    end
  end

  describe '#refresh_token' do
    before do
      DropboxApiV2.configure do |c|
        c.app_key = 'app-key'
        c.app_secret = 'app-secret'
      end
    end

    after do
      DropboxApiV2.config.app_key = nil
      DropboxApiV2.config.app_secret = nil
    end

    it 'posts the refresh grant to the oauth host and returns the new token with its expiry' do
      expect(DropboxApiV2).to receive(:make_request) do |request|
        expect(request).to be_a(DropboxApiV2::OAuthRequest)
        expect(request.url).to eq('https://api.dropbox.com/oauth2/token')
        expect(request.encoding).to eq(:url_encoded)
        expect(request.params).to eq(
          grant_type: 'refresh_token',
          refresh_token: 'rt-123',
          client_id: 'app-key',
          client_secret: 'app-secret'
        )

        response('access_token' => 'sl.new-token', 'expires_in' => 14_400, 'token_type' => 'bearer')
      end

      token = subject.refresh_token('rt-123')

      expect(token).to be_a(DropboxApiV2::Token)
      expect(token.access_token).to eq('sl.new-token')
      expect(token.expires_in).to eq(14_400)
      expect(token.expires_at).to be_within(5).of(Time.now + 14_400)
    end

    # the exchange is authorized by the app, the access token of the client plays no part
    it 'does not send the access token of the client' do
      expect(DropboxApiV2).to receive(:make_request) do |request|
        expect(request.headers).not_to include('Authorization')

        response('access_token' => 'sl.new-token')
      end

      subject.refresh_token('rt-123')
    end
  end

  describe 'traversal' do
    let(:walker) { instance_double(DropboxApiV2::FolderWalker) }

    subject { described_class.new(token, walker: walker) }

    it 'delegates #entries to the walker' do
      expect(walker).to receive(:entries).with(folder_link, path: '', recursive: true, link_password: nil)

      subject.entries(folder_link)
    end

    it 'delegates #files to the walker' do
      expect(walker).to receive(:files).with(folder_link, path: '/sub', recursive: false, link_password: 'secret')

      subject.files(folder_link, path: '/sub', recursive: false, link_password: 'secret')
    end

    it 'builds its own walker when none is injected' do
      expect(described_class.new(token).walker).to be_a(DropboxApiV2::FolderWalker)
    end
  end
end
