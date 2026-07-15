# frozen_string_literal: true

module DropboxApiV2
  class APIError < StandardError
    REQUEST_ID_HEADER = 'x-dropbox-request-id'

    attr_reader :body,
                :headers,
                :http_status,
                :tag,
                :message,
                :request_id

    def initialize(http_status, body, headers = {})
      @http_status = http_status
      @body = body
      @headers = headers || {}

      super(parse_error)
    end

    private

    def parse_error
      @request_id = @headers[REQUEST_ID_HEADER] || 'unknown'
      @tag = error_tag
      @message = summary

      "Request #{@request_id}; #{http_status}: #{@message}"
    end

    # rpc endpoints nest the tag under error, oauth2 puts a bare string there
    def error_tag
      return nil unless @body.is_a?(Hash)

      error = @body['error']
      error.is_a?(Hash) ? error['.tag'] : error
    end

    # rpc endpoints answer with an error_summary, oauth2 with an error_description,
    # and a malformed request with plain text
    def summary
      return @body.to_s.strip unless @body.is_a?(Hash)

      @body['error_summary'] || @body['error_description'] || @body.to_s
    end
  end

  class BadInputError < APIError; end

  class NotAuthorizedError < APIError; end

  class NoPermissionsError < APIError; end

  class ServerError < APIError; end

  # 409, the request was well formed but the endpoint refused it
  class EndpointError < APIError; end

  class SharedLinkNotFoundError < EndpointError; end

  class SharedLinkAccessDeniedError < EndpointError; end

  class TooManyRequestsError < APIError
    RETRY_AFTER_HEADER = 'retry-after'

    # seconds to wait before retrying, 0 when Dropbox did not say
    def retry_after
      return headers[RETRY_AFTER_HEADER].to_i if headers[RETRY_AFTER_HEADER]

      body.is_a?(Hash) ? body.dig('error', 'retry_after').to_i : 0
    end
  end
end
