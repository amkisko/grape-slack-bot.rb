# CHANGELOG

## Unreleased

## 4.0.0 (2026-12-18)

- BREAKING: Require Ruby >= 3.4 and Active Support >= 8.0.5.2.
- Reject signed Slack requests with a malformed timestamp or a signature that is not the full `v0=` digest form; return HTTP 401.
- Prefer the signed POST body for command, interaction, and event routes; drop query-string fields before dispatch.
- Validate interaction, command, and event payload shapes before calling handlers.
- Match slash-command routes by the longest token with a word boundary.
- Escape callback storage owner ids, verify stored ownership on read, and refuse stale view bindings.
- Raise when callback creation or view-index writes fail instead of continuing after a false store result.
- Parse Slack API JSON responses fully and require a boolean `ok`; drop truncated success-prefix shortcuts.
- Keep Slack API parser and network failure details out of logs and raised error causes.
- Accept `commands` response URLs under the existing HTTPS host checks.
- Reject invalid command arguments and non-positive pagination inputs.
- Skip `SlackBot::DevConsole` log blocks when logging is disabled so callers do not build discarded messages.

## 3.0.1 (2026-11-19)

- Acknowledge Slack requests with a truly empty HTTP 200 body under Grape JSON format, so slash commands and interactions that open modals no longer show a blank ephemeral message.

## 3.0.0 (2026-11-18)

- Define modular Slack handlers with `SlackBot::Schema` and register them alongside existing Config handlers (RFC-0002).
- Accept Slack shortcuts, message actions, view closures, and POST requests to the Options Load URL. Keep GET options requests available.
- Declare modal and message replies with `respond_with`, including submission validation, modal pushes, and `response_url` replies.
- Add `ApiClient#views_push` and `ApiClient#response_url_post`.
- Read the interaction payload and workspace from the signed POST body.
- Keep request and callback contents out of development logs.

## 2.1.3 (2026-11-07)

- Memoize parsed JSON in `SlackBot::ApiResponse#data` so repeated reads do not re-parse the response body
- Encode Slack API request bodies with `JSON.generate` instead of ActiveSupport `Hash#to_json`
- Verify Slack signatures with `HMAC.digest` and binary `secure_compare`; cache the request body for the verify pass
- Keep `ApiResponse` hot-path shortcuts always on; drop `SlackBot::PressureOpts` / `SLACK_PRESSURE_*` feature flags
- Return HTTP 401 when Slack request signature verification fails
- Clamp a negative `Retry-After` value to zero before the bounded retry
- Fail closed when release confirmation input reaches EOF
- Require a matching `CHANGELOG.md` version heading before publish
- Give the test workflow read-only `contents` permission

## 2.1.2 (2026-09-15)

- Allow grape 4.x by expanding the runtime dependency to `< 5.0`

## 2.1.1 (2026-09-07)

- Store SlackBot config in `@slack_bot_config` so Grape 3.3+ can keep `Endpoint::Options` in `@config`

## 2.1.0 (2026-07-10)

- Add `block_action` registration for message-level block action buttons outside modal callbacks
- Add `user_session_resolver` and `event_dispatcher` configuration hooks for session lookup and background event dispatch
- Acknowledge Slack event retries with an empty 200 response so duplicate deliveries do not run handlers twice
- Skip `bot_message` event payloads at ingress to avoid handler loops from bot echoes
- Retry Slack API requests once when rate limited, sleeping at most 3 seconds before the retry
- Fix `scheduled_messages_list` to send the `channel` argument to the Slack API
- Fix team verification when `SLACK_TEAM_ID` is unset so requests are rejected instead of matching any team
- Raise `SlackBot::Errors::ConfigurationError` when required configuration is missing
- Raise `SlackBot::Errors::BlockActionNotImplemented` when an unregistered block action is submitted
- Require `faraday` `>= 2.14.3`

## 2.0.1 (2026-05-31)

- Allow `grape` 3.x by expanding the runtime dependency to `< 4.0`
- Replace SimpleCov and JUnit formatter test wiring with Polyrun coverage and failure reporting
- Move lint and type-check execution into Polyrun `before_suite` hooks
- Refresh development and release tooling, CI, and repository maintenance configuration

## 2.0.0 (2025-11-06)

- Fix status code handling for empty/false responses - ensure 200 OK instead of 204 No Content
- Fix closure variable scoping issues in helper methods using `define_method` for proper variable capture
- Fix missing `interaction_klass` method handling in `handle_block_actions_view` using `respond_to?` check
- Fix `resolve_user_session` method availability in test contexts
- Improve error handling for handler classes without `interaction_klass` method
- Add timestamp validation to signature verification to prevent replay attacks (security improvement)
- Add comprehensive error handling for JSON parsing failures
- Add network error handling for all Slack API client methods (Faraday exceptions)
- Add custom error classes: `CallbackUserMismatchError`, `InvalidPayloadError`, `SlackApiError`, `UnknownActionTypeError`
- Replace all generic `raise` statements with custom error classes
- Add error handling for unknown event types in events endpoint
- Simplify `verify_current_user!` method for better readability
- Improve error messages and error handling throughout the codebase
- Add RBS type signatures for better type checking and IDE support
- Add StandardRB configuration for consistent code style
- Update gemspec to include RBS signature files

## 1.8.2 (2024-12-17)

- Update Slack API client to have more chat methods

## 1.8.1 (2024-12-08)

- Clean up dependencies

## 1.8.0 (2024-05-24)

- Rewind incoming request body when reading it

## 1.7.2 (2024-05-16)

- Fix request secret headers parsing

## 1.7.0 (2024-05-16)

- Add `usersList` and `chat.postEphemeral` methods
- Core upgrades and clean up

## 1.6.3 (2023-08-30)

- Implement callback for modals

## 1.6.2 (2023-08-30)

- Allow custom handler names for associating with interactions

## 1.6.1 (2023-08-30)

- Unify command, event and interaction rendering methods

## 1.6.0 (2023-08-30)

- Better visibility for missing handlers

## 1.5.8 (2023-08-30)

- Fix event registration
- Update event interaction example

## 1.5.7 (2023-08-30)

- Raise error if handler class not resolved
- App home interaction example added
- Callback logic and usage fixed
- Views improvements

## 1.5.0 (2023-08-30)

- Complete upgrade of callback storage logic

## 1.4.0 (2023-08-30)

- Allow setting callback expiration time on save and update

## 1.3.0 (2023-08-30)

- Clean up callback arguments, remove unused `method_name`

## 1.2.3 (2023-08-30)

- Minor fix for Events API

## 1.2.2 (2023-08-30)

- `SlackBot::Callback.find` method will raise `SlackBot::Errors::CallbackNotFound` if callback is not resolved or has wrong data

## 1.2.1 (2023-08-30)

- Extract `SlackBot::Logger` to separate file

## 1.2.0 (2023-08-30)

- Remove `Rails.logger` dependency, make logger configurable

## 1.1.0 (2023-08-30)

- Set minimum ruby version requirement to 2.5.0

## 1.0.5 (2023-08-29)

- Add superclass `SlackBot::Error` for all errors

## 1.0.2 (2023-08-29)

- Soften dependencies version requirements

## 1.0.1 (2023-08-29)

- Bump Faraday version to 2.7.10

## 1.0.0 (2023-08-29)

- Initial version
