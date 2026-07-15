# frozen_string_literal: true

require 'json'
require 'dropbox_api_v2/http_request'

module DropboxApiV2
  # Requests to content.dropboxapi.com. Unlike the rpc endpoints they carry their arguments
  # in a header and answer with the raw bytes of a file instead of json.
  class ContentRequest < HTTPRequest
    ARG_HEADER = 'Dropbox-API-Arg'

    def url
      build_url(DropboxApiV2.config.content_base_url)
    end

    # download endpoints must be called with an empty body
    def params
      nil
    end

    def headers
      super.merge(ARG_HEADER => api_arg)
    end

    private

    # the header has to be ascii only, so file names in other alphabets are \uXXXX escaped
    def api_arg
      JSON.generate(raw_params.compact, ascii_only: true)
    end
  end
end
