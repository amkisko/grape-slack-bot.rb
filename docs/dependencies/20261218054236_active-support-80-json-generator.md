# Active Support 8.0 JSON generation with json 3

## Participants

Andrei Makarov

## Dependency

The rails80 appraisal selected activesupport 8.0.5.2 and json 3.3.1
on MRI 3.4.13. The other three appraisals use activesupport 8.1.4.1.

## Symptom

Grape could not serialize responses. The rails80 run failed 73 of 443
examples, including responses with no Slack API call.

## Evidence

With the original rails80 lock, run the following in a checkout with
that bundle installed.

```sh
export BUNDLE_GEMFILE="$PWD/gemfiles/rails80.gemfile"
bundle exec ruby -ractive_support -ractive_support/json -e 'puts ActiveSupport::JSON.encode(ok: true)'
bundle exec rspec --format progress
```

The first command failed without loading the bot. Active Support's
`JSONGemEncoder#stringify` called `JSON.generate` with `quirks_mode`.
The generator raised `ArgumentError: unknown keyword: quirks_mode`.
The installed json 3.3.1 CHANGES.md describes unknown keyword rejection
in the 3.0.0.rc1 section. The 8.1.4.1 appraisals passed with json 3.3.1.

## Suggested fix

Keep the rails80 appraisal on json >= 2.21.2 and < 3. The lower bound
follows the [earlier json assessment](20260907141000_json-cve-2026-71847.md).
With 2.21.2 the encoder printed `{"ok":true}` and all 443 examples passed.
This constraint applies only to the appraisal. Consumers running Active
Support 8.0 must choose a compatible json version in their own bundle.
The gemspec does not force a downgrade for Active Support 8.1.

## Next

Remove the constraint when the encoder probe and suite pass with json 3
on the supported Active Support 8.0 version.

## Source

- [Appraisal definitions](../../Appraisals)
- [Resolved bundle](../../gemfiles/rails80.gemfile.lock)
- [Request audit and resource samples](../issues/20261218052748_slack-request-audit.md)
