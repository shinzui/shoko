# 0.2.0.0

First Hackage release. Holds the store-neutral event queries and evidence shared by
the Kiroku and Kafka adapters, without a database dependency. The adapters re-export
`Shoko.Adapter.EventStore`, so hosts rarely need to depend on this package directly.

An `EventQuery` combines a stream, category, or topic scope with finite limits, a
history policy, a correlation source, an event type, and a payload decoder. Absence
and exactly-once claims need `AppendOnlyDuringRun`, the source owner's promise that
history is not removed or rewritten during the run.

`Shoko.Adapter.EventStore.Internal` is exposed for adapter packages and has no
stability promise.
