# DevConsole skips block work when disabled

## Participants

Andrei Makarov

## Decisions

- Route `log_input`, `log_output`, and `log_check` through `log` with a block so `enabled?` is checked before any caller block runs.
- Keep the existing prefix contract (`>>>`, `<<<`, `!!!`) and string-argument call sites unchanged.

## Effects

- When DevConsole is off, first-party and consumer blocks that build log strings are not evaluated.
- Specs cover disabled block skip for `log`, `log_input`, `log_output`, and `log_check`.
- Focused RSpec for the three prefix helpers: 6 examples, 0 failures (full `bundle exec rspec` blocked locally by native gem build on this host).

## Next

- Consumers that kept a local enabled?-first override can drop it after upgrading past this fix.
