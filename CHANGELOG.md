# 0.3.0.0

First Hackage release of Shoko, a Haskell DSL for specifying and verifying observable
behavior across distributed systems. The project is experimental and is tested with
GHC 9.12.4.

`shoko-core` provides typed, inspectable scenarios with capability and correlation
preflight and bounded Pass, Fail, or Unknown verdicts backed by explicit evidence.
Workflow blocks compose under namespaces, and vocabularies and bindings combine across
independent contexts. Scenarios can check results against each other with `holds` and
`agreeOn`, and run declared independent actions with `concurrently`. Reports use
result schema v3.

`shoko-cli` turns a compiled registry of scenarios into a command-line host with
`list`, `explain`, `check`, and `run`, strict configuration, and atomic JSON reports.

Evidence adapters are separate packages with their own versions, so a host depends
only on the transports it uses. Released alongside this version:
shoko-postgres-adapter 0.2.0.0, shoko-http-adapter 0.2.0.0, shoko-email-adapter
0.2.0.0, shoko-event-store 0.2.0.0, shoko-event-store-sql 0.2.0.0,
shoko-kiroku-adapter 0.2.0.0, and shoko-kafka-adapter 0.2.0.0.
