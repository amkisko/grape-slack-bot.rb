# Active Support, Rack, and Addressable advisory floors

## Participants

Andrei Makarov

## Dependency

- activesupport: Gemfile.lock base `8.1.3` → `8.1.4.1`; rails80 appraisal `8.0.5.2`; gemspec floor `>= 8.0.5.2`
- rack: base `3.2.6` → `3.2.9` (runtime direct, `~> 3.0`)
- addressable: base `2.9.0` → `2.10.0` (transitive via webmock in the test graph)

## Symptom

`bundle-audit check` reported GHSA entries on every lockfile. Dependabot security update jobs for activesupport, addressable, and rack failed repeatedly on `main`.

## Evidence

- Commands: `bundle-audit check` before update; `bundle lock --update` then per-gemfile locks; `bundle-audit check --gemfile-lock <path> --no-update` after.
- Before: activesupport 8.1.3 / 8.1.3.1 / 7.2.3.2, rack 3.2.6, addressable 2.9.0 flagged.
- After: all current lockfiles report `No vulnerabilities found`.
- GHSA-8474-xrp6-wh69 patched versions are only `~> 8.0.5, >= 8.0.5.2` and `>= 8.1.4.1`. No 7.2 release exists. This gem does not call `safe_constantize` and does not mount Action Cable.
- Advisory URLs: https://github.com/rails/rails/security/advisories/GHSA-8474-xrp6-wh69 , https://github.com/rails/rails/security/advisories/GHSA-2w9f-fxwj-w2qf , Rack and Addressable GHSA entries named in bundler-audit output for 3.2.6 / 2.9.0.

## Suggested fix

Upgrade lockfiles and raise the Active Support gemspec floor. Replace the 7.2 appraisal with an 8.0.5.2 appraisal. Do not ignore GHSA-8474 on a 7.2 lockfile.

## Next

- Keep Dependabot grouped bundler updates; security jobs should stay quiet while locks remain patched.
- Watch for the next Rack / Addressable / Active Support advisory wave.

## Source

- Gemfile.lock
- gemfiles/*.gemfile.lock
- Appraisals
- grape-slack-bot.gemspec
