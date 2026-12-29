# 0.2.0.0

First Hackage release. Provides `Shoko.Adapter.Http`, previously part of the
unpublished shoko-adapters package, with the same module names.

Declare each allowed endpoint with a fixed URL, method, response limit, and
capabilities, then build handlers with `httpActionHandler` and
`httpObservationHandler`. Requests verify TLS, follow no redirects, ignore ambient
proxies, never retry, and stop at the remaining deadline or response limit.
Observations require GET and a declared business-key query parameter.

Evidence contains only the endpoint name, method, and status. URLs, bodies,
authorization, and headers are never rendered.
