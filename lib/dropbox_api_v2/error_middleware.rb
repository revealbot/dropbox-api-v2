# frozen_string_literal: true

require 'faraday'
require 'dropbox_api_v2/errors'

module DropboxApiV2
  class ErrorMiddleware < Faraday::Middleware
    ENDPOINT_ERROR_STATUS = 409

    STATUS_ERRORS = {
      400 => ::DropboxApiV2::BadInputError,
      401 => ::DropboxApiV2::NotAuthorizedError,
      403 => ::DropboxApiV2::NoPermissionsError,
      429 => ::DropboxApiV2::TooManyRequestsError
    }.freeze

    ENDPOINT_ERRORS = {
      'shared_link_not_found' => ::DropboxApiV2::SharedLinkNotFoundError,
      'shared_link_access_denied' => ::DropboxApiV2::SharedLinkAccessDeniedError
    }.freeze

    def on_complete(env)
      return if env.success?

      raise error_class(env.status, env.body).new(env.status, env.body, env.response_headers)
    end

    private

    def error_class(status, body)
      return ::DropboxApiV2::ServerError if status >= 500
      return endpoint_error_class(body) if status == ENDPOINT_ERROR_STATUS

      STATUS_ERRORS.fetch(status, ::DropboxApiV2::APIError)
    end

    # unlike other statuses, 409 needs the body to tell what went wrong
    def endpoint_error_class(body)
      return ::DropboxApiV2::EndpointError unless body.is_a?(Hash)

      ENDPOINT_ERRORS.fetch(body.dig('error', '.tag'), ::DropboxApiV2::EndpointError)
    end
  end
end
