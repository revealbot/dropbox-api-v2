# Dropbox API v2 Client

## Overview

dropbox-api-v2 is a Ruby gem that provides a client for the [Dropbox API v2](https://www.dropbox.com/developers/documentation/http/documentation). It is focused on working with shared links: classifying them, walking shared folders, and turning files into direct media urls.

## Features

- Look up a shared link and tell a file from a folder.
- List a shared folder, one page at a time or fully walked, recursively or not.
- Turn any shared file into a direct content url.
- Assemble a shared folder into a flat, serializable list of its files.
- Download the bytes of a shared file.
- Fetch a file's thumbnail as bytes with its content type.
- Refresh a short lived access token.
- Handle API errors with custom exceptions, including rate limiting.

## Installation

The gem is not on rubygems.org, install it from this repository. Add this line to your application's Gemfile:
```ruby
gem 'dropbox-api-v2', git: 'https://github.com/revealbot/dropbox-api-v2.git', tag: 'v0.1.1'
```
Then, run:
```sh
bundle install
```

## Configuration

The hosts default to Dropbox, so they only need configuring to override them. The app credentials have no default and are needed to refresh an access token:
```ruby
require 'dropbox_api_v2'

DropboxApiV2.configure do |config|
  config.app_key = ENV['DROPBOX_APP_KEY']
  config.app_secret = ENV['DROPBOX_APP_SECRET']
end
```

## Usage

### Creating a Client

The client takes a user access token, the one stored on a `dropbox_account`:
```ruby
client = DropboxApiV2::Client.new(dropbox_account.access_token)
```

All endpoints used here need a real user token. App auth is not enough, `get_shared_link_file` rejects it outright.

### Refreshing an Access Token

Dropbox access tokens are short lived. The refresh token is the long lived one and stays valid until the user revokes it. `#refresh_token` returns a `Token` with the new access token and when it expires:
```ruby
token = client.refresh_token(dropbox_account.refresh_token)
token.access_token   # "sl.new-token"
token.expires_in     # 14400, the seconds Dropbox granted
token.expires_at     # a Time, expires_in from now
```

The exchange is authorized by `app_key` and `app_secret` rather than by the access token of the client, so it works on a client holding an expired one. An expired token surfaces as a `NotAuthorizedError` tagged `expired_access_token`, which is the cue to refresh and retry:
```ruby
begin
  client.files(url)
rescue DropboxApiV2::NotAuthorizedError
  token = client.refresh_token(dropbox_account.refresh_token)
  dropbox_account.update!(access_token: token.access_token, token_expires_at: token.expires_at)
  retry
end
```

A revoked refresh token comes back as a `BadInputError` tagged `invalid_grant`, which means the user has to authorize the app again.

### Classifying a Shared Link

Ask Dropbox what a link points at rather than guessing from its shape, the link formats have changed over time (`/s/`, `/scl/fi/`, `/scl/fo/`):
```ruby
entry = client.shared_link_metadata(url)

if entry.file?
  entry.raw_url
elsif entry.folder?
  client.files(url)
end
```

For a password protected link, pass `link_password:` here and on every other call.

### Reading a Folder

`#files` and `#entries` walk a shared folder link, following both pages and nested folders:
```ruby
client.files(url)                    # every file, at any depth
client.files(url, recursive: false)  # only the files directly inside
client.entries(url)                  # files, folders and deleted entries
client.entries(url, path: '/clips')  # starting from a subfolder
```

To page through a single level yourself:
```ruby
page = client.list_folder(url)       # path is '' for the shared root, not '/'
page.cursor
page.more?
page = client.list_folder_continue(page.cursor)
```

Entries expose both paths. `path_lower` is case folded and is what the API expects back, `path_display` keeps the original casing and is what to show to people:
```ruby
file = client.files(url).first
file.name           # "Vertical-Video.MOV"
file.path_lower     # "/subfolder/vertical-video.mov"
file.path_display   # "/Subfolder/Vertical-Video.MOV"
file.size
```

### Getting a Media URL

For a file link the metadata already carries the url:
```ruby
client.media_url(file_url)
# => "https://www.dropbox.com/scl/fi/mk1mxu9/Vertical-video.MOV?rlkey=abc&raw=1"
```

Folder listings carry no url, so a file inside a folder has to be asked for by path against the original **folder** link:
```ruby
client.files(folder_url).map do |file|
  client.media_url(folder_url, path: file.path_lower)
end
```

That is one call per file. On a large folder it will hit the rate limit, so bound the concurrency and honour `retry_after`.

`media_url` appends `?raw=1`, which renders or streams the file inline. `Entry#download_url` appends `?dl=1` instead, which forces a download. Both redirect to `dl.dropboxusercontent.com`, and both drop any flag the original link already carried, since `dl` wins over `raw` when both are present.

If the bytes are the goal and no url needs to persist, skip the round trip:
```ruby
client.shared_link_file(folder_url, path: '/subfolder/clip.mov')
```

### A Folder as a Structure

`#folder` assembles a shared folder into a ready to serialize structure: the folder's `id`, `name`, `type` and a flat list of every file it holds, at any depth, each with a resolved `media_url`:
```ruby
client.folder(folder_url).to_h
# {
#   id: "id:892...",
#   name: "Creatives",
#   type: "folder",
#   files: [
#     { id: "id:a1b...", media_url: "https://www.dropbox.com/scl/fi/aaa/A.MOV?rlkey=k&raw=1",
#       type: "video", name: "A.MOV", size: 1048576 },
#     { id: "id:c3d...", media_url: "https://www.dropbox.com/scl/fi/bbb/B.jpg?rlkey=k&raw=1",
#       type: "image", name: "B.jpg", size: 20480 }
#   ]
# }
```

`type` is `"image"`, `"video"` or `"other"`, guessed from the file extension since Dropbox exposes no mime type. A folder is always `"folder"`. The individual pieces are on the entries too, so you can build the structure yourself when you want to bound the requests:
```ruby
files = client.files(folder_url)
files.each { |file| file.media_url = client.media_url(folder_url, path: file.path_lower) }
files.map(&:to_h)
```

`#folder` resolves one media url per file, so it makes as many requests as there are files. On a large folder that will hit the rate limit, so honour `retry_after`, and drive the loop above yourself if you need to bound the concurrency.

### Getting a Thumbnail

A thumbnail is the image itself, not a link. Fetch it by the file's id or by a shared link, and get back a `Thumbnail` carrying the bytes and their content type:
```ruby
thumbnail = client.thumbnail_for_id(file.id)   # file.id is the "id:..." from a listing
thumbnail = client.thumbnail_for_url(file_url)  # or a shared link

thumbnail.body   # the image bytes, write them to a file or stream them onward
thumbnail.type   # "image/jpeg"
```

By id, the file has to live in the authenticated user's own Dropbox. By url works for any shared link, and reaches a file nested under a folder link with `path`:
```ruby
client.thumbnail_for_url(folder_url, path: '/subfolder/clip.mov')
client.thumbnail_for_url(protected_url, link_password: 'secret')
```

The size defaults to `w640h480` and the format to `jpeg`. Both are configurable, `format` is `"jpeg"` or `"png"`, `size` is one of Dropbox's steps from `w32h32` up to `w2048h1536`:
```ruby
client.thumbnail_for_id(file.id, format: 'png', size: 'w256h256')
```

Dropbox streams the bytes as `application/octet-stream`, so `type` reflects the requested `format` rather than the response. A file that cannot be thumbnailed (an unsupported type, for instance) raises an `EndpointError`.

### Handling Errors

Every error is a `DropboxApiV2::APIError` carrying `http_status`, `tag`, `error_summary` as its `message`, and the `request_id` to quote to Dropbox support:

| Error | Raised on |
| --- | --- |
| `BadInputError` | 400, a malformed request |
| `NotAuthorizedError` | 401, a missing or expired token |
| `NoPermissionsError` | 403, the token may not do this |
| `EndpointError` | 409, the endpoint refused the request |
| `SharedLinkNotFoundError` | 409, tagged `shared_link_not_found` |
| `SharedLinkAccessDeniedError` | 409, tagged `shared_link_access_denied` |
| `TooManyRequestsError` | 429, rate limited |
| `ServerError` | 5xx |

```ruby
begin
  client.files(url)
rescue DropboxApiV2::SharedLinkNotFoundError
  # the link is gone or was never real
rescue DropboxApiV2::TooManyRequestsError => e
  sleep(e.retry_after)
  retry
end
```

## Development

The gem is tested against Ruby 3.0 and up. To run the specs and the linter:
```sh
bundle install
bundle exec rake
```
