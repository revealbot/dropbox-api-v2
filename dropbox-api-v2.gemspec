# frozen_string_literal: true

$LOAD_PATH.unshift(::File.join(::File.dirname(__FILE__), 'lib'))

require 'dropbox_api_v2/version'

Gem::Specification.new do |s|
  s.name = 'dropbox-api-v2'
  s.version = DropboxApiV2::VERSION
  s.required_ruby_version = '>= 3.0.0'
  s.summary = 'Ruby client for Dropbox API v2'
  s.author = 'Revealbot'
  s.email = 'dev@revealbot.com'
  s.license = 'MIT'
  s.homepage = 'https://github.com/revealbot/dropbox-api-v2'
  s.metadata = {
    'source_code_uri' => 'https://github.com/revealbot/dropbox-api-v2',
    'rubygems_mfa_required' => 'true'
  }

  ignored = Regexp.union(
    /\A\.editorconfig/,
    /\A\.git/,
    /\A\.rubocop/,
    /\A\.travis.yml/,
    /\A\.vscode/,
    /\Atest/
  )
  s.files = `git ls-files`.split("\n").reject { |f| ignored.match(f) }
  s.require_paths = ['lib']

  s.add_runtime_dependency 'faraday', '>= 2.12.2', '< 3'
end
