# frozen_string_literal: true

module DropboxApiV2
  # Traverses a shared folder link. Dropbox ignores the recursive flag of list_folder when
  # a shared_link is given, so nested folders have to be walked one level at a time.
  #
  # It only talks to #list_folder and #list_folder_continue of the client, which keeps the
  # traversal free of any http concern.
  class FolderWalker
    attr_reader :client

    def initialize(client)
      @client = client
    end

    def entries(url, path: '', recursive: true, link_password: nil)
      walk(url, path, recursive, link_password)
    end

    def files(url, path: '', recursive: true, link_password: nil)
      walk(url, path, recursive, link_password).select(&:file?)
    end

    private

    def walk(url, path, recursive, link_password)
      level = pages(url, path, link_password)
      return level unless recursive

      level.flat_map do |entry|
        # path_lower is relative to the shared root and is what the api expects back
        next entry unless entry.folder?

        [entry, *walk(url, entry.path_lower, recursive, link_password)]
      end
    end

    # a folder listing is spread over as many pages as Dropbox decides
    def pages(url, path, link_password)
      page = client.list_folder(url, path: path, link_password: link_password)
      entries = page.to_a

      while page.more?
        page = client.list_folder_continue(page.cursor)
        entries.concat(page.to_a)
      end

      entries
    end
  end
end
