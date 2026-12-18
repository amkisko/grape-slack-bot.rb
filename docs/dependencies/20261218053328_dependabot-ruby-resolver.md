# Dependabot Bundler resolver used Ruby 3.0.7

## Participants

Andrei Makarov

## Dependency

- Dependabot Bundler updater (GitHub-hosted)
- Project `.ruby-version`: `4.0.10`
- gemspec `required_ruby_version` was `>= 3`

## Symptom

Dependabot security update workflows on `main` failed with `dependency_file_not_resolvable`. The updater reported `current Ruby version is = 3.0.7` while resolving `activesupport`, `rack`, and `addressable`. `polyrun >= 2.2.2` requires Ruby >= 3.4, so resolution failed.

## Evidence

- Example run: https://github.com/amkisko/grape-slack-bot.rb/actions/runs/47513058453 (2026-12-05)
- Log excerpt: `Because polyrun >= 2.2.2 depends on Ruby >= 3.4 and Gemfile depends on polyrun >= 2.2.9, Ruby >= 3.4 is required. So, because current Ruby version is = 3.0.7, version solving has failed.`
- Upstream lag: Dependabot's supported Ruby patch list trails `.ruby-version` pins such as 4.0.10 (see dependabot/dependabot-core#16111 and open RUBY_VERSIONS bumps).

## Suggested fix

Raise `required_ruby_version` to `>= 3.4` so Dependabot's RubyRequirementSetter selects a 3.4.x entry instead of 3.0.7. Keep the local security pin at 4.0.10. Clear current advisories in lockfiles so security jobs have nothing to reopen immediately.

## Next

- Confirm the next Dependabot bundler run resolves on Ruby 3.4.x.
- If `.ruby-version` 4.0.10 still trips `tool_version_not_supported` on version updates, track dependabot-core Ruby version list bumps.

## Source

- grape-slack-bot.gemspec
- .ruby-version
- https://github.com/dependabot/dependabot-core/issues/16111
