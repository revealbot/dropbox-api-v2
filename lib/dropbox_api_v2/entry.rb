# frozen_string_literal: true

require 'dropbox_api_v2/media_url'

module DropboxApiV2
  # A file, folder or deleted metadata object. Dropbox tells them apart with a .tag field.
  class Entry
    class << self
      def build(data)
        tags.fetch(data['.tag'], self).new(data)
      end

      private

      def tags
        {
          'file' => FileEntry,
          'folder' => FolderEntry,
          'deleted' => DeletedEntry
        }
      end
    end

    attr_reader :data

    def initialize(data)
      @data = data
    end

    def [](key)
      data[key]
    end

    def tag
      data['.tag']
    end

    def id
      data['id']
    end

    def name
      data['name']
    end

    # case folded, use it for further api calls
    def path_lower
      data['path_lower']
    end

    # keeps the real casing, use it for anything user facing
    def path_display
      data['path_display']
    end

    # only present on metadata of a shared link, entries of a folder listing have no url
    def url
      data['url']
    end

    def raw_url
      MediaUrl.raw(url) if url
    end

    def download_url
      MediaUrl.download(url) if url
    end

    def file?
      false
    end

    def folder?
      false
    end

    def deleted?
      false
    end
  end

  class FileEntry < Entry
    def size
      data['size']
    end

    def rev
      data['rev']
    end

    def content_hash
      data['content_hash']
    end

    def client_modified
      data['client_modified']
    end

    def server_modified
      data['server_modified']
    end

    def file?
      true
    end
  end

  class FolderEntry < Entry
    def shared_folder_id
      data['shared_folder_id']
    end

    def folder?
      true
    end
  end

  class DeletedEntry < Entry
    def deleted?
      true
    end
  end
end
