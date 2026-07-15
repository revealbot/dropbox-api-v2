# frozen_string_literal: true

module DropboxApiV2
  class HTTPResponse
    REQUEST_ID_HEADER = 'x-dropbox-request-id'

    attr_reader :status, :headers, :parsed_body, :request_id

    def initialize(status, headers, body)
      @status = status
      @headers = headers || {}
      @parsed_body = body
      @request_id = @headers[REQUEST_ID_HEADER]
    end
  end
end
