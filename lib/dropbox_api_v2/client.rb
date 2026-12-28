# frozen_string_literal: true

require 'dropbox_api_v2/collection'
require 'dropbox_api_v2/content_request'
require 'dropbox_api_v2/entry'
require 'dropbox_api_v2/error_middleware'
require 'dropbox_api_v2/errors'
require 'dropbox_api_v2/folder_walker'
require 'dropbox_api_v2/http_request'
require 'dropbox_api_v2/http_response'
require 'dropbox_api_v2/media_url'
require 'dropbox_api_v2/oauth_request'
require 'dropbox_api_v2/thumbnail'
require 'dropbox_api_v2/token'

module DropboxApiV2
  class Client
    METADATA_PATH = '2/sharing/get_shared_link_metadata'
    LIST_FOLDER_PATH = '2/files/list_folder'
    LIST_FOLDER_CONTINUE_PATH = '2/files/list_folder/continue'
    SHARED_LINK_FILE_PATH = '2/sharing/get_shared_link_file'
    THUMBNAIL_PATH = '2/files/get_thumbnail_v2'
    TEMPORARY_LINK_PATH = '2/files/get_temporary_link'
    TOKEN_PATH = 'oauth2/token'
    REFRESH_GRANT = 'refresh_token'

    # Dropbox's own default size is a tiny w64h64, this is a more useful preview.
    THUMBNAIL_FORMAT = 'jpeg'
    THUMBNAIL_SIZE = 'w640h480'
    THUMBNAIL_MODE = 'strict'

    attr_reader :access_token, :walker

    def initialize(access_token, walker: nil)
      @access_token = access_token
      @walker = walker || FolderWalker.new(self)
    end

    # the default output shows the access token, keep it out of logs and error reports
    def inspect
      "#<#{self.class.name}>"
    end

    # Metadata of a shared link. Returns a FileEntry or a FolderEntry, branch on #file?
    # rather than on the shape of the url, Dropbox has changed link formats before.
    # Pass path to address a file nested under a shared folder link.
    def shared_link_metadata(url, path: nil, link_password: nil)
      response = post(METADATA_PATH, url: url, path: path, link_password: link_password)
      Entry.build(response.parsed_body)
    end

    # A single page of a shared folder. Path is '' for the shared root, not '/'.
    def list_folder(url, path: '', link_password: nil, **params)
      response = post(LIST_FOLDER_PATH, params.merge(path: path, shared_link: shared_link(url, link_password)))
      Collection.new(response)
    end

    def list_folder_continue(cursor)
      Collection.new(post(LIST_FOLDER_CONTINUE_PATH, cursor: cursor))
    end

    # Every entry under a shared folder link, pages and nested folders followed.
    def entries(url, path: '', recursive: true, link_password: nil)
      walker.entries(url, path: path, recursive: recursive, link_password: link_password)
    end

    def files(url, path: '', recursive: true, link_password: nil)
      walker.files(url, path: path, recursive: recursive, link_password: link_password)
    end

    # Direct content url of a shared file, or of a file nested under a shared folder link.
    # Folder listings carry no url, so each file costs one call, mind the rate limit.
    def media_url(url, path: nil, link_password: nil)
      shared_link_metadata(url, path: path, link_password: link_password).raw_url
    end

    # A short lived direct download url for a file in the authenticated user's own Dropbox,
    # addressed by its id or path. Unlike shared-link resolution this works for a file in a
    # shared folder the user is a member of, which Dropbox refuses to reach through the folder
    # link. The link redirects to dl.dropboxusercontent.com and expires in ~4 hours, so resolve
    # it close to when the bytes are fetched. Needs the files.content.read scope.
    def temporary_link(path)
      post(TEMPORARY_LINK_PATH, path: path).parsed_body['link']
    end

    # A shared folder assembled into a FolderEntry whose files are the flat list of every
    # file it holds, each carrying a resolved media_url. Call to_h on it for id, name, type
    # and files. Resolving the urls is one call per file on top of the listing, so a large
    # folder makes many requests, mind the rate limit.
    def folder(url, link_password: nil)
      entry = shared_link_metadata(url, link_password: link_password)
      # the link stays out of the message, its rlkey gives access to the file
      raise ArgumentError, 'the link is not a folder link' unless entry.folder?

      entry.files = files_with_media_urls(url, link_password)
      entry
    end

    # Raw bytes of a shared file, skipping the media url round trip. Content endpoints
    # do not support app auth, this one needs a user access token.
    def shared_link_file(url, path: nil, link_password: nil)
      request = ContentRequest.new(
        SHARED_LINK_FILE_PATH,
        { url: url, path: path, link_password: link_password },
        auth_headers
      )
      DropboxApiV2.make_request(request).parsed_body
    end

    # A thumbnail of a file addressed by its id (or path) in the account. The file has to live
    # in the authenticated user's own Dropbox. Returns a Thumbnail whose body is the image bytes.
    def thumbnail_for_id(id, format: THUMBNAIL_FORMAT, size: THUMBNAIL_SIZE)
      thumbnail({ '.tag' => 'path', 'path' => id }, format, size)
    end

    # A thumbnail of a file addressed by a shared link. Pass path to reach a file nested under
    # a shared folder link, and link_password for a protected link. Returns a Thumbnail.
    def thumbnail_for_url(url, path: nil, link_password: nil, format: THUMBNAIL_FORMAT, size: THUMBNAIL_SIZE)
      resource = { '.tag' => 'link', 'url' => url, 'path' => path, 'password' => link_password }.compact
      thumbnail(resource, format, size)
    end

    # Trades a refresh token for a fresh access token. Access tokens are short lived,
    # the refresh token is the long lived one and stays valid until the user revokes it.
    # Authorized by the app credentials, so it needs app_key and app_secret to be configured.
    # Returns a Token carrying the new access token and when it expires.
    def refresh_token(token)
      request = OAuthRequest.new(
        TOKEN_PATH,
        grant_type: REFRESH_GRANT,
        refresh_token: token,
        client_id: DropboxApiV2.config.app_key,
        client_secret: DropboxApiV2.config.app_secret
      )
      body = DropboxApiV2.make_request(request).parsed_body
      Token.new(body['access_token'], body['expires_in'])
    end

    private

    def thumbnail(resource, format, size)
      request = ContentRequest.new(
        THUMBNAIL_PATH,
        { resource: resource, format: format, size: size, mode: THUMBNAIL_MODE },
        auth_headers
      )
      Thumbnail.new(DropboxApiV2.make_request(request).parsed_body, format)
    end

    def files_with_media_urls(url, link_password)
      files(url, link_password: link_password).each do |file|
        file.media_url = media_url(url, path: file.path_lower, link_password: link_password)
      end
    end

    def shared_link(url, link_password)
      { url: url, link_password: link_password }.compact
    end

    def post(path, params = {})
      DropboxApiV2.make_request(HTTPRequest.new(path, params, auth_headers))
    end

    def auth_headers
      { 'Authorization' => "Bearer #{access_token}" }
    end
  end
end
