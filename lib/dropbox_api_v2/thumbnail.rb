# frozen_string_literal: true

module DropboxApiV2
  # The bytes of a thumbnail together with their content type. Unlike a media url this is the
  # image itself, see Client#thumbnail_for_id and Client#thumbnail_for_url.
  class Thumbnail
    CONTENT_TYPES = {
      'jpeg' => 'image/jpeg',
      'png' => 'image/png'
    }.freeze

    attr_reader :body, :format

    def initialize(body, format)
      @body = body
      @format = format
    end

    # the mime type of the body. Dropbox streams thumbnails as octet-stream, so the type
    # comes from the requested format rather than the response.
    def type
      CONTENT_TYPES.fetch(format, 'application/octet-stream')
    end
  end
end
