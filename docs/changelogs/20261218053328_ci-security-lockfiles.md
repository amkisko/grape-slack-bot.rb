# CI recovery and security lockfile floors

## Participants

Andrei Makarov

## Decisions

- Relock every graph so `activesupport`, `rack`, and `addressable` meet current advisory floors.
- Raise the published gem contract to `required_ruby_version >= 3.4` and `activesupport >= 8.0.5.2`.
- Replace the `rails72` appraisal with `rails80` (`~> 8.0.5`, `>= 8.0.5.2`). Rails did not ship a 7.2 patch for GHSA-8474-xrp6-wh69.
- Keep CI MRI pins at 3.4.13 and 4.0.10. Those builds failed on 2026-11-19 because `ruby/setup-ruby` had not published the builds yet; the versions are available now.

## Effects

- Root and appraisal lockfiles audit clean with `bundle-audit check --no-update`.
- Dependabot security jobs for `/` were failing because the updater resolved with Ruby 3.0.7 from `required_ruby_version >= 3` while `polyrun` needs Ruby >= 3.4. Raising the gemspec floor targets a Dependabot-supported 3.4.x resolver.
- Collateral lock bump: `grape` 4.0.0 → 4.2.1 on the 8.x graphs (`activesupport >= 8.0` peer). Call sites stay on the existing Grape extension surface; classification `patch-safe` for this tree.
- Local `bundle install` on this host cannot compile `bigdecimal` 4.1.4 (Command Line Tools SDK TBD parse error). CI Linux runners remain the install proof.

## Next

- Push the branch and confirm the `test` workflow on GitHub Actions.
- Cut a gem release that publishes the new Ruby and Active Support floors when ready.

## Source

- docs/dependencies/20261218053328_activesupport-rack-addressable-security.md
- docs/dependencies/20261218053328_dependabot-ruby-resolver.md
- .github/workflows/test.yml
- Appraisals
- grape-slack-bot.gemspec
