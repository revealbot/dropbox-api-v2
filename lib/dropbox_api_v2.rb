# frozen_string_literal: true

require 'json'
require 'faraday'

require 'dropbox_api_v2/client'
require 'dropbox_api_v2/configuration'

module DropboxApiV2
  # Ruby client for Dropbox API v2

  class << self
    def configure
      yield config
    end

    def config
      @config ||= DropboxApiV2::Configuration.new
    end

    # every endpoint of the api is a post, the rpc ones send json, the content ones an empty body
    def make_request(request)
      connection = Faraday.new do |conn|
        conn.use      DropboxApiV2::ErrorMiddleware
        conn.request  :json
        conn.response :json
      end

      response = connection.post(request.url, request.params, request.headers)
      DropboxApiV2::HTTPResponse.new(response.status, response.headers, response.body)
    end
  end
end
