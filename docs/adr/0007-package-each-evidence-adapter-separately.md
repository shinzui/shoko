# Package each evidence adapter separately

Date: 2026-12-29

Status: Accepted

## Context

[ADR 0001](0001-use-jitsurei-standards-and-the-seihou-haskell-flake.md) began with a
single `shoko-adapters` package. It grew to six transports, so a host that only
issued HTTP requests also built hasql, kiroku-store, and librdkafka. The git-only
`rdkafka-hs` dependency also made every adapter impossible to publish on Hackage,
and one native check rebuilt and retested all transports after any change.

## Decision

Give each adapter its own package, named `shoko-<transport>-adapter`: PostgreSQL,
HTTP, email, Kiroku, Message DB, and Kafka. Keep the `Shoko.Adapter.*` module names,
so consumers change only their Cabal dependencies. There is no umbrella package,
since it would bring back the combined dependency set.

Code shared by the event readers lives in two support packages. `shoko-event-store`
holds store-neutral queries, scan evaluation, and evidence. `shoko-event-store-sql`
holds the PostgreSQL snapshot scanner used by Kiroku and Message DB. The division
keeps hasql out of the Kafka adapter. Their `Shoko.Adapter.EventStore.Internal` and
`Shoko.Adapter.EventStore.Sql` modules are exposed because Cabal cannot hide a
module from hosts while sharing it across packages; they carry no stability promise.

Each adapter package owns its tests. The Kiroku and Message DB readers must satisfy
one contract, so it lives in the test-only `shoko-event-store-conformance` package
instead of being duplicated.

## Consequences

A new adapter is a new package with its own native check. `shoko-kafka-adapter` is
the only package with a dependency that is absent from Hackage; whether to publish the others is a
separate release decision. Internal bounds must be updated across more Cabal files
when `shoko-core` or an adapter support package has a major version change.

Update, 2026-12-29: shoko-kafka-adapter now depends on rdkafka-hs 1.2.0.0 from
Hackage, so every adapter package can be published.
