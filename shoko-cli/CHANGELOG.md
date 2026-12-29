# 0.3.0.0

First Hackage release. The version now matches shoko-core, and the two packages are
released together.

Build a scenario host by passing a compiled `Registry` to `runShokoCli`, or capture a
run with `executeCli`. Hosts provide `list`, `explain`, `check`, and `run`. `explain`
and `check` inspect scenarios and policy without acquiring resources or reading
credential values.

Configuration is strict: declared defaults, one explicit YAML file, bound environment
variables, and named options, with unknown keys rejected. Neither environment
variables nor options can enlarge the capabilities a policy grants, and synthetic
operations also need `--allow-synthetic` on each run.

Reports use core result schema v3. `--output` writes a completed file atomically and
never replaces an existing one. Exit codes are 0 Pass, 1 Fail, 2 invalid invocation,
configuration, or policy, 3 Unknown, and 4 runner fault.

The `shoko` executable contains in-memory demos. `shoko-consumer-host` is an example
host with composed workflows, idempotent retries, and concurrent duplicates.
