# 0.2.0.0

First Hackage release. Provides `Shoko.Adapter.Kiroku`, previously part of the
unpublished shoko-adapters package, with the same module names. Supports kiroku-store
0.11.

Read one Kiroku stream or category as durable evidence, correlated by a business-key
field or by exact execution metadata. Each poll rescans the bounded scope in a
read-only snapshot and compares it with a baseline taken before the actions, so events
that commit late at lower positions are not missed. The adapter starts no publisher or
subscription and advances no checkpoints.
