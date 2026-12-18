# Signed Slack requests and callback recovery

## Participants

Andrei Makarov

## Decisions

Audit the library at 4903f14. The initial check at aee40ff has identical
runtime and spec sources. Exercise synthetic Rack requests and local storage
before changing handlers. Use WebMock for outbound calls.

Ranked candidates from source inspection, pending regression checks.

1. Signed ingress. Check query-only fields reaching command and event
   handlers, malformed timestamp and version, and repeat session lookup.
2. Callback storage. Test colliding keys, stale view bindings and false writes
   before and after the Views API call.
3. Dispatch. Check nested command selection and later lines, non-object
   events, and the legacy interaction modal path.
4. Egress. Test truncated success, non-object responses, error diagnostics
   and command response destinations.
5. Pressure. Measure request authentication, user resolution, action dispatch
   and command lookup. Check the cost of exceptions when no resolver exists,
   unused header processing, argument construction and repeated route scans.
6. Packaging. Check the runtime need for ostruct.

## Effects

Gate at 1000 operations per stage. Baseline max times 1.15 rounded
up for wall (256 ms), CPU (118 ms), RSS (72370586 bytes), parse (2 us),
Rack (458 us) and dispatch (3 us). Allocation target 200000, down from
209030. The gate is local to this run. Keep improving while over target.
Round 1 targets allocations by removing the permissive hex conversion.

### Findings and disposition

The following findings have high confidence from local tests. Security
ratings describe the observed boundary only. No live Slack calls ran.

- High, confirmed, likelihood low, impact high for scoped reads.
  `isolation/Callback.storage_key/scoped-record`. With custom identifiers
  containing delimiters, two owners could address the same record.
  `Callback.find` returned the wrong record. The HTTP handler still had
  a second owner check. Escape owner IDs, verify stored ownership and
  bind reads to the supplied user. The shared store tests cover both
  writes and a changed owner field. Generated hex IDs alone did not
  reproduce this collision.
- Medium, confirmed, likelihood low, impact medium.
  `binding/GrapeExtension.POST/handler-params`. A sender with a valid
  signed body could supply a missing team via the query, or add fields
  to handler and dispatcher inputs. Matching body fields took precedence.
  The interaction identity already came from the body. Preserve the
  command path token and exclude query values before POST dispatch.
  No signature forgery or production access was demonstrated.
- Medium, confirmed, likelihood medium, impact medium.
  `disclosure/ApiResponse.data/parser-log`. A malformed synthetic
  upstream reply appeared in logger output. Remove parser and network
  detail from diagnostics and error causes. Production logs were not
  inspected.
- Medium, ingress. A correct digest without the version marker passed.
  A nonnumeric time raised ArgumentError. Check the full signature and
  reject malformed time with HTTP 401. The comparison still requires
  a valid MAC. The freshness window alone does not deduplicate events.
- High, storage. A view index could overwrite its primary, a moved
  callback still resolved by its prior view, and an older deletion
  could remove a replacement binding. Separate index keys, validate
  the current primary on read and expire the index independently.
  Creation and post-API index writes now report explicit false results.
  No repeat Slack request follows a failed index write.
- Medium, dispatch. Later lines and shorter routes could select the
  wrong command. Match the longest initial token with a word boundary,
  preserve ancestor order and honor the nested class. Lookup remains
  linear in route count. Reject malformed actions, state, event and
  argument fields before calling handlers. Validate positive paging
  inputs and use integer page counts.
- Medium, egress. A truncated success prefix returned true. Parse the
  entire response once and require boolean ok. Support command response
  URLs under the existing HTTPS host checks. Legacy modal opening called
  a missing writer and updates dropped the supplied view hash. Reuse
  the callback instance variable and forward the revision.
- Low, measurement. Building three 8192-byte success fixtures allocated
  97941 objects in a single check. Compute padding from encoded overhead
  once. The repeated check returned 42 against a limit of 1000.
  This measures fixture construction only.

### State and scope

The configured store owns the only callback record, including user,
channel, arguments, view and handler. The index stores an ID. The
default TTL is 15 minutes. A lost primary cannot be rebuilt locally.
Reopen the view through the owning application. After deployment,
an old view-ID-only lookup can miss until the view is saved again.
There is no dual read of the ambiguous old key. Deleted records
stop resolving immediately even if an index survives until expiry.
A lookup by ID costs one read. Lookup by view costs at most two,
including the primary check. Direct `read_view_callback_id` now costs
up to two reads instead of one. A save costs one or two writes.
The application adapter controls durability and atomicity across
processes. Two separate writes are not a transaction.

The review covered HTTP ingress, session resolution, callback storage,
command and event dispatch, Web API and response URL traffic, logs,
package contents, CI configuration and the local release gate. Only
the consumer owns job execution, database queries, proxies, retention,
rate limits and session lifecycle. Existing GET menu options still use
query values outside the signed body. Prefer the POST endpoint for
identity-sensitive lookups. The consumer must authorize such reads.
No UI, browser, native client, device, model, deployed service,
production replay or end-to-end Slack rendering was assessed. The
library provides no independently running worker or metrics service.

### Pressure run

2026-12-18 05:27 to 05:44 UTC, Darwin arm64, MRI 4.0.10. Isolated
4903f14 baseline and edited library with the same original lock.
The integrated checkout had a concurrent dependency refresh. Its
samples are separate. No network or fixture disk growth in the probe.
CPU time serves as the energy proxy. RSS is process_lifetime including
startup, fixtures and warmup. No per-stage memory claim.

`bundle exec ruby -Ilib benchmarks/schema.rb --self-test` returned
1, 3 and 7 us for parse, Rack and dispatch, 1 ms total. Direct
`bundle exec ruby -Ilib benchmarks/schema.rb schema` returned
1, 109, 2 us and 82.78 ms wall, 82.51 ms CPU before changes.
Each sample used 100 warmups and a 127-byte block action with a
signed Rack request. Run `SLACK_BENCH_REPS=1000 bundle exec ruby -Ilib benchmarks/schema.rb schema`
or substitute 250. A fresh Python parent collected
`resource.getrusage(resource.RUSAGE_CHILDREN).ru_maxrss` in bytes.
Alternate base and edited order in the closing comparison. The raw
rows below record round, load, parse/Rack/dispatch p95 us, wall ms,
CPU ms, peak RSS bytes and allocated objects.

1. Allocations. Compare the full versioned digest. One focused example
   passed. 207030, above target. Continue.
2. Unsigned fields. Remove query-only values. All 15 transport tests
   passed. Allocation gate still open.
3. Invalid dispatches. Validate the incoming envelope. 17 tests passed,
   then an extra field exposed a validation skip. Reopen.
4. Invalid dispatches. Validate command and event bodies independently
   of payload presence. 17 tests passed. No malformed event dispatched.
5. Session lookups. Resolve once per command, down from twice. 70
   transport and extension tests passed.
6. Allocations. Avoid raising for an absent optional resolver.
   204030, still above target. Same 70 tests passed.
7. Allocations. Read the required Rack headers directly. 189030,
   gate passed. Same 70 tests passed.
8. CPU. Remove the immediately invalidated body cache and rewind in
   ensure. Max 75.89 ms under 85 ms. Same 70 tests passed.
9. Allocations. Reuse empty action extractors. 187030 under 187500.
   All 32 Schema, response and transport tests passed.
10. Allocations. Using string action keys still allocated 187030.
    Missed 186000 despite 92 passing tests. Reverted the trial and
    its proposed ceiling, retained 187500.
11. Route CPU. Replace per-call regex construction with prefix matching.
    131 config, Schema and extension tests passed after three failures.
    At 128 registered commands all samples met the 10 ms diagnostic
    target. Rechecked the full signed path.

Stop after 11 rounds. No further high-confidence allocation candidate
on the measured path. All five closing edited samples passed, including
one 237.46 ms wall outlier. Median CPU moved from 83.16 to 77.07 ms.
No uniform latency or RSS improvement claimed. The integrated checkout
also passed three high-load samples. No CI ceilings changed.

```text
base 250 1.0 160.0 2.0 28.77 27.44 62849024 52280
base 1000 1.0 85.0 2.0 87.4 85.91 62799872 209030
base 1000 1.0 183.0 2.0 112.4 92.72 62259200 209030
base 250 1.0 81.0 2.0 27.84 25.98 63225856 52280
base 250 1.0 170.0 2.0 36.05 28.3 63700992 52280
base 1000 1.0 261.0 2.0 210.19 99.16 62390272 209030
base 1000 1.0 398.0 2.0 222.14 102.04 62554112 209030
base 1000 1.0 139.0 2.0 178.81 92.44 62930944 209030
01 1000 1.0 107.0 2.0 85.21 84.96 63340544 207030
01 1000 1.0 121.0 2.0 83.79 82.94 62898176 207030
01 1000 1.0 112.0 2.0 83.96 83.65 63176704 207030
02 1000 1.0 111.0 2.0 82.71 82.54 62652416 207030
02 1000 1.0 102.0 2.0 83.27 83.12 62291968 207030
02 1000 1.0 102.0 2.0 80.51 80.24 62799872 207030
03 1000 1.0 107.0 2.0 82.73 82.21 63225856 207030
03 1000 1.0 115.0 2.0 86.35 85.95 63127552 207030
03 1000 1.0 106.0 2.0 82.07 81.59 62324736 207030
04 1000 2.0 136.0 2.0 94.59 89.37 62603264 207030
04 1000 1.0 103.0 2.0 80.97 80.78 62144512 207030
04 1000 1.0 194.0 2.0 100.69 96.34 62504960 207030
05 1000 1.0 100.0 2.0 79.52 79.4 62078976 207030
05 1000 1.0 110.0 2.0 82.47 82.25 63209472 207030
05 1000 1.0 104.0 2.0 81.76 81.6 62668800 207030
06 1000 1.0 101.0 2.0 80.18 80.04 62308352 204030
06 1000 1.0 114.0 2.0 82.61 82.01 61751296 204030
06 1000 1.0 112.0 2.0 82.94 82.69 62472192 204030
07 1000 1.0 110.0 2.0 77.88 77.25 62554112 189030
07 1000 1.0 94.0 2.0 74.78 74.64 62521344 189030
07 1000 1.0 89.0 2.0 73.35 73.2 62947328 189030
08 1000 1.0 101.0 2.0 76.35 75.89 62783488 189030
08 1000 1.0 94.0 2.0 74.14 73.99 61652992 189030
08 1000 1.0 92.0 2.0 73.24 73.13 62537728 189030
09 1000 1.0 83.0 2.0 71.01 70.88 62095360 187030
09 1000 1.0 90.0 2.0 74.59 74.44 62537728 187030
09 1000 1.0 104.0 2.0 80.63 79.96 62947328 187030
10 1000 1.0 90.0 2.0 75.55 75.37 61833216 187030
10 1000 1.0 92.0 2.0 76.04 75.89 61784064 187030
10 1000 1.0 98.0 2.0 74.32 74.16 62029824 187030
11 1000 1.0 87.0 2.0 74.66 74.51 61816832 187030
11 1000 1.0 98.0 2.0 78.25 78.05 62062592 187030
11 1000 1.0 97.0 2.0 76.96 76.8 62210048 187030
end-tree 250 1.0 85.0 2.0 21.1 21.07 63700992 46780
end-tree 1000 1.0 87.0 2.0 77.14 77.07 62210048 187030
end-tree 1000 1.0 93.0 2.0 75.15 74.93 61980672 187030
end-tree 250 1.0 76.0 2.0 19.96 19.95 63684608 46780
end-tree 250 1.0 124.0 2.0 21.06 21.01 62947328 46780
end-tree 1000 1.0 104.0 2.0 77.54 77.34 62685184 187030
end-tree 1000 1.0 89.0 2.0 74.91 74.73 62881792 187030
end-tree 1000 1.0 123.0 2.0 237.46 82.33 62193664 187030
end-base 250 1.0 92.0 2.0 23.2 23.18 63324160 52280
end-base 1000 1.0 115.0 2.0 83.43 83.32 62488576 209030
end-base 1000 1.0 103.0 2.0 79.75 79.59 62816256 209030
end-base 250 1.0 137.0 2.0 24.95 24.92 62619648 52280
end-base 250 1.0 121.0 2.0 24.78 24.76 63209472 52280
end-base 1000 1.0 111.0 2.0 83.41 83.27 62128128 209030
end-base 1000 1.0 108.0 2.0 81.23 81.07 63242240 209030
end-base 1000 1.0 118.0 2.0 83.89 83.16 62226432 209030
integrated 250 1.0 72.0 2.0 21.23 21.22 62668800 42280
integrated 1000 1.0 72.0 2.0 70.34 70.2 70680576 169030
integrated 1000 1.0 87.0 2.0 69.94 69.74 62865408 169030
integrated 250 1.0 103.0 2.0 22.34 22.19 61931520 42280
integrated 250 1.0 70.0 2.0 21.73 21.72 62914560 42280
integrated 1000 1.0 93.0 2.0 73.23 72.82 63717376 169030
```

The route check ran `bundle exec ruby -Ilib tmp/pressure-dec/routes.rb "$count"`
with 8, 128, 128, 8, 8 and 128 routes in each checkout. Reproduce the
diagnostic by saving this script at that relative path.

```ruby
require 'slack_bot'
endpoint = SlackBot::Config.new.slash_command_endpoint(:game)
Integer(ARGV.first).times { |i| endpoint.command("play#{i}", SlackBot::Command) }
text = "play#{Integer(ARGV.first)-1} count=2"
100.times { endpoint.find_command_config(text) }
start = Process.clock_gettime(Process::CLOCK_PROCESS_CPUTIME_ID)
before = GC.stat(:total_allocated_objects)
1000.times { raise unless endpoint.find_command_config(text) }
puts [ARGV.first, ((Process.clock_gettime(Process::CLOCK_PROCESS_CPUTIME_ID)-start)*1000).round(2), GC.stat(:total_allocated_objects)-before].join(" ")
```

Raw CPU ms and allocations per 1000 lookups.

```text
base 8   9.47/31006 9.33/31006 9.45/31006
edit 8   1.17/1006 1.30/1006 1.44/1006
base 128 76.05/151006 74.25/151006 75.67/151006
edit 128 7.06/3006 7.59/3006 7.55/3006
```

### Dependency checks

The working branch moved during the run. The separate staged refresh
already selected Polyrun 3.2.2. Its installed CHANGELOG.md, entry 3.0.0,
records the RSpec support rename. With the new lock, `bundle exec rspec --format progress`
stopped at `require "polyrun/rspec"` before any examples. Adapt the
helper, register failure output once and require Polyrun >= 3 for
development. This is a consumer migration. No upstream defect inferred.

`ostruct` 0.6.3 was only used in the Grape extension spec. Move it
to development and keep its version. The other runtime dependencies
serve Rack parsing, Grape routing, Active Support helpers and Faraday
HTTP. No replacement or custom client. This pass did not review
registry freshness or the full supply chain.

Dependency probes on 2026-12-18 05:40 to 05:44 UTC, Darwin arm64.
Isolated copies of the edited source with the staged bundle before and
after reclassifying ostruct and aligning the test helper requirement.
In the second comparison only rails80 changed the json resolution.
Each process cold-started `bundle exec ruby -Ilib -rslack_bot -e 'SlackBot::Config.new'`.
A fresh Python parent collected child peak RSS bytes and user plus
system CPU ms. Order was base, edit, edit, base, base, edit.
Use `gem build grape-slack-bot.gemspec --output package.gem` and
`wc -c package.gem` for package bytes. The gem file includes compressed
contents. Each pair measured 35840 bytes on both sides. No directional
boot speed claim.

- MRI 4.0.10. Summed regular files under unique runtime gem directories
  by following `runtime_dependencies` from the gemspec. 29 packages
  and 18349300 bytes became 28 and 18325725, down 23575 bytes.
  Base RSS/CPU 48955392/471.40, 49414144/424.58, 49430528/419.96.
  Edited 49315840/482.22, 49217536/455.40, 48807936/397.19.
- MRI 3.4.13. The [rails80 compatibility change](../dependencies/20261218054236_active-support-80-json-generator.md)
  affects the existing json parser and generator. Neither JSON.load
  nor the removed creation options are used. Only the test bundle
  selects 2.21.2. Summed files in the json gem and extension directories
  rose from 834478 to 851877 bytes. Base RSS/CPU 48988160/436.84,
  49561600/421.45, 49102848/447.99. Edited 49545216/430.82,
  49463296/410.69, 49807360/655.16.

### Verification

The default RuboCop cache path was read-only. The checkout run used
`RUBOCOP_CACHE_ROOT=tmp/rubocop`. Isolated gem installs used
`SDKROOT="$(xcrun --sdk macosx --show-sdk-path)"` and `bundle install --jobs 3`.
The gem directories are temporary. Tests used `BUNDLE_FROZEN=true`.

- `bundle exec rspec --format progress` passed 420 examples before edits
  and 444 on the integrated branch. Same command passed all 444 on each
  of the four matrix entries after the rails80 fix. Set `BUNDLE_GEMFILE`
  to the corresponding file in `gemfiles/`. MRI 3.4.13 ran rails80
  and rails8ruby34. MRI 4.0.10 ran rails8ruby4. TruffleRuby 40.0.0
  ran rails8truffleruby.
- `make lint` passed RuboCop on 77 files and RBS validation.
  `POLYRUN_COVERAGE=1 make test` passed all five workers. The checkout
  also contained a previous coverage fragment, so no coverage increase
  is inferred.
- `env -u SLACK_SIGNING_SECRET bundle exec ruby benchmarks/load.rb`
  passed the local 600 by 12 KiB API row. Its disabled memory counters
  were not used for pressure results.
- `BUNDLE_WITHOUT=development bundle exec ruby -Ilib -rslack_bot -e 'abort if Gem.loaded_specs.key?("ostruct"); puts SlackBot::Config.new.class'`
  printed SlackBot::Config.
- `for file in Gemfile.lock gemfiles/*.gemfile.lock; do echo "$file"; bundle exec bundle-audit check --no-update --gemfile-lock "$file" || exit; done`
  returned no matches on five locks using the local advisory database.
- `git diff --check` passed.

## Next

Coordinate rollout with existing view lifetimes. Confirm the application
uses POST for sensitive option lookups. The app owns durable event
deduplication and recovery when the callback store becomes unavailable.

## Source

- [Slack request verification and command response URL example](https://docs.slack.dev/authentication/verifying-requests-from-slack/)
- [Schema contract](../../rfcs/0002-slack-schema.md)
- [Request probe](../../benchmarks/schema.rb)
- [Transport regression tests](../../spec/slack_bot/schema_transport_spec.rb)
- [Callback regression tests](../../spec/slack_bot/callback_spec.rb)
