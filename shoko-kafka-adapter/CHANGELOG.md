# 0.2.0.0

First Hackage release. Provides `Shoko.Adapter.Kafka`, previously part of the
unpublished shoko-adapters package, with the same module names. Uses rdkafka-hs 1.2
from Hackage; building requires librdkafka, and executables must use `-threaded`.

Read one topic as durable evidence, correlated by record key, a named header, or a
payload field. Reads start at the read-committed end offsets captured before the
actions. Retention, deletion, or partition changes seen during the run make coverage
incomplete. Compaction cannot be detected, so the topic owner must exclude it.
Execution-ID correlation is not supported.

The reader never joins a consumer group, commits offsets, or creates topics. Topic
names, keys, headers, payloads, and broker addresses are never rendered.
