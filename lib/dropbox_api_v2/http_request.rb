# frozen_string_literal: true

require 'dropbox_api_v2/version'
require 'uri'

module DropboxApiV2
  class HTTPRequest
    attr_reader :raw_path, :raw_params, :raw_headers

    def initialize(path, params = {}, headers = {})
      @raw_path = path
      @raw_params = params
      @raw_headers = headers
    end

    def url
      build_url(DropboxApiV2.config.api_base_url)
    end

    # Dropbox rejects nulls for optional fields, they have to be omitted instead
    def params
      raw_params.compact
    end

    def headers
      raw_headers.merge(
        'Accept' => 'application/json',
        'User-Agent' => "ruby-dropbox-api-v2/#{DropboxApiV2::VERSION}"
      )
    end

    # the faraday request middleware that encodes the body, rpc endpoints take json
    def encoding
      :json
    end

    # the headers carry the access token and the oauth params carry the app secret,
    # so only the path is shown
    def inspect
      "#<#{self.class.name} #{raw_path}>"
    end

    private

    def build_url(base_url)
      uri = URI.parse(base_url)
      uri.path = "/#{raw_path}"
      uri.to_s
    end
  end
end
