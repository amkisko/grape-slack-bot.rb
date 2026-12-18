# Client query cache

Use this reference for reusable query results or normalized entities that a client uses to serve reads.

## Contract

- Name the authoritative source and whether each client read uses a query result, an entity, or a fresh response.
- Include type, stable identifier, arguments, authorization scope, representation, and version in identity where they change the result. Check query completeness separately from entity presence.
- Define cold, warm, stale, refreshing, failed, and evicted states. Name the event that starts a refresh and the permitted stale duration.
- Define which committed mutations update or invalidate which results. For optimistic updates, define rollback and the rule for resolving conflicts with authoritative state.
- Name what survives navigation, reload, process restart, and client upgrades. Define what clears or becomes inaccessible at logout or a principal change. If a local draft or queued write is the only accepted copy, give it a durable-state contract.
- Set byte, entry, and retention bounds.

## Validate observable behavior

- Navigate cold, then revisit or remount using the same cache or the documented persisted copy. Confirm which layer answered the warm read.
- Change each relevant identity dimension and verify isolation or intended reuse. Switch principal or log out and verify that the previous principal's private data is inaccessible.
- Commit a write and verify the details, collections, aggregates, and derived counts that should change. Exercise both optimistic success and rollback when supported.
- Fail the refresh after a successful write. If the write committed independently, show that success and report the refresh failure separately.
- Check that background refresh preserves usable stale content when the product permits it. Exercise delayed results and verify that readers stay within the promised consistency and freshness bounds.
- Exercise the persistence boundaries the product promises. Exhaust cache capacity and verify bounded eviction and correct misses.

Record request count, transferred bytes, visible transitions, stale duration, invalidation lag, and source work when comparing cold and warm behavior. Identify the outcome supported by each measurement.

Read `http-response-cache.md` when browsers or intermediaries can also reuse HTTP responses. Use `engineering-audit` application reliability mode when the question is what the person sees or can do after a connectivity or lifecycle interruption.
