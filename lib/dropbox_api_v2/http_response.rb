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

    # the body of a token refresh carries the access token, keep it out of logs and error reports
    def inspect
      "#<#{self.class.name} status=#{status} request_id=#{request_id.inspect}>"
    end
  end
end
