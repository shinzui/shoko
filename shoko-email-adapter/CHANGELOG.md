# 0.2.0.0

First Hackage release. Provides `Shoko.Adapter.Email` and the Resend reader in
`Shoko.Adapter.Email.Resend`, previously part of the unpublished shoko-adapters
package, with the same module names.

Observe received email against a complete baseline taken before the actions, within
explicit list, detail, byte, and time limits. Send controlled input to approved
addresses with a stable idempotency key; a send is attempted once and never retried.
Acceptance by the provider is not evidence of receipt, which must be observed
separately. Addresses, content, headers, and credentials are never rendered.

Coverage is sampled: `eventually` can Pass, while `never` and `exactlyOnce` cannot.
The `shoko-email-smoke` executable is an example host.
