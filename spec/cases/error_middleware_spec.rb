# frozen_string_literal: true

require 'spec_helper'

describe DropboxApiV2::ErrorMiddleware do
  let(:status) { 200 }
  let(:body) { { 'name' => 'clip.MOV' } }
  let(:response_headers) { { 'x-dropbox-request-id' => '9f2c1a' } }
  let(:env) do
    e = Faraday::Env.new
    e.status = status
    e.body = body
    e.response_headers = response_headers
    e
  end

  it 'when response is not an error' do
    expect { described_class.new.on_complete(env) }.not_to raise_error
  end

  context 'when the token is rejected' do
    let(:status) { 401 }
    let(:body) { { 'error_summary' => 'expired_access_token/', 'error' => { '.tag' => 'expired_access_token' } } }

    it 'raises NotAuthorizedError' do
      expect { described_class.new.on_complete(env) }.to raise_error(DropboxApiV2::NotAuthorizedError)
    end
  end

  context 'when access is denied' do
    let(:status) { 403 }

    it 'raises NoPermissionsError' do
      expect { described_class.new.on_complete(env) }.to raise_error(DropboxApiV2::NoPermissionsError)
    end
  end

  context 'when the request is malformed' do
    let(:status) { 400 }
    let(:body) { 'Error in call to API function' }

    it 'raises BadInputError with the plain text body' do
      expect { described_class.new.on_complete(env) }
        .to raise_error(DropboxApiV2::BadInputError, /Error in call to API function/)
    end
  end

  # oauth2 does not share the error shape of the rpc api: the tag is a bare string
  # under error, and the human readable part is error_description
  context 'when the oauth2 exchange is rejected' do
    let(:status) { 400 }
    let(:body) do
      { 'error' => 'invalid_grant', 'error_description' => 'refresh token is invalid or revoked' }
    end

    it 'raises BadInputError reading the flat error shape' do
      expect { described_class.new.on_complete(env) }.to raise_error(DropboxApiV2::BadInputError) do |error|
        expect(error.tag).to eq('invalid_grant')
        expect(error.message).to eq('refresh token is invalid or revoked')
      end
    end
  end

  context 'when Dropbox is down' do
    let(:status) { 503 }

    it 'raises ServerError' do
      expect { described_class.new.on_complete(env) }.to raise_error(DropboxApiV2::ServerError)
    end
  end

  # 409 is the one status where the body decides which error it is
  context 'when the endpoint refuses the request' do
    let(:status) { 409 }

    context 'when the shared link does not exist' do
      let(:body) do
        { 'error_summary' => 'shared_link_not_found/.', 'error' => { '.tag' => 'shared_link_not_found' } }
      end

      it 'raises SharedLinkNotFoundError' do
        expect { described_class.new.on_complete(env) }
          .to raise_error(DropboxApiV2::SharedLinkNotFoundError, /shared_link_not_found/)
      end
    end

    context 'when the shared link is not accessible' do
      let(:body) do
        { 'error_summary' => 'shared_link_access_denied/.', 'error' => { '.tag' => 'shared_link_access_denied' } }
      end

      it 'raises SharedLinkAccessDeniedError' do
        expect { described_class.new.on_complete(env) }.to raise_error(DropboxApiV2::SharedLinkAccessDeniedError)
      end
    end

    context 'when the tag is not a known one' do
      let(:body) { { 'error_summary' => 'path/not_found/', 'error' => { '.tag' => 'path' } } }

      it 'falls back to EndpointError' do
        expect { described_class.new.on_complete(env) }.to raise_error(DropboxApiV2::EndpointError)
      end
    end

    context 'when the body is not json' do
      let(:body) { 'something went wrong' }

      it 'falls back to EndpointError' do
        expect { described_class.new.on_complete(env) }.to raise_error(DropboxApiV2::EndpointError)
      end
    end
  end

  context 'when rate limited' do
    let(:status) { 429 }
    let(:body) { { 'error_summary' => 'too_many_requests/', 'error' => { '.tag' => 'too_many_requests' } } }
    let(:response_headers) { { 'x-dropbox-request-id' => '9f2c1a', 'retry-after' => '300' } }

    it 'raises TooManyRequestsError carrying the backoff' do
      expect { described_class.new.on_complete(env) }.to raise_error(DropboxApiV2::TooManyRequestsError) do |error|
        expect(error.retry_after).to eq(300)
      end
    end

    context 'when the backoff is only in the body' do
      let(:response_headers) { {} }
      let(:body) do
        { 'error_summary' => 'too_many_requests/', 'error' => { '.tag' => 'too_many_requests', 'retry_after' => 15 } }
      end

      it 'reads it from there' do
        expect { described_class.new.on_complete(env) }.to raise_error(DropboxApiV2::TooManyRequestsError) do |error|
          expect(error.retry_after).to eq(15)
        end
      end
    end

    context 'when Dropbox did not say how long to wait' do
      let(:response_headers) { {} }

      it 'is zero' do
        expect { described_class.new.on_complete(env) }.to raise_error(DropboxApiV2::TooManyRequestsError) do |error|
          expect(error.retry_after).to eq(0)
        end
      end
    end
  end

  describe 'the raised error' do
    let(:status) { 409 }
    let(:body) { { 'error_summary' => 'shared_link_not_found/.', 'error' => { '.tag' => 'shared_link_not_found' } } }

    it 'carries the status, tag and request id' do
      expect { described_class.new.on_complete(env) }.to raise_error(DropboxApiV2::APIError) do |error|
        expect(error.http_status).to eq(409)
        expect(error.tag).to eq('shared_link_not_found')
        expect(error.request_id).to eq('9f2c1a')
        expect(error.message).to eq('shared_link_not_found/.')
        expect(error.to_s).to eq('Request 9f2c1a; 409: shared_link_not_found/.')
      end
    end
  end
end
