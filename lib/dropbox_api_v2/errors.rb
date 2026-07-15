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
      @tag = @body.is_a?(Hash) ? @body.dig('error', '.tag') : nil
      @message = summary

      "Request #{@request_id}; #{http_status}: #{@message}"
    end

    # rpc endpoints answer with a json error_summary, malformed requests with plain text
    def summary
      return @body.to_s.strip unless @body.is_a?(Hash)

      @body.fetch('error_summary', @body.to_s)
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
