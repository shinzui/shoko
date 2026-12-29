# 0.2.0.0

First Hackage release. Provides `Shoko.Adapter.Postgres`, previously part of the
unpublished shoko-adapters package, with the same module names.

Describe typed, read-only queries with `rowExists`, `rowAbsent`, `rowCount`, and
`columnValue`. Every query names its table and the column holding the selected
business key; there is no raw SQL or unscoped constructor. Each sample uses its own
connection, a read-only transaction, and a statement timeout taken from the remaining
budget. Failures have typed categories, and raw database errors are discarded because
they can contain parameters and credentials.

Evidence is sampled, so it cannot establish continuous absence or exactly-once
delivery.
