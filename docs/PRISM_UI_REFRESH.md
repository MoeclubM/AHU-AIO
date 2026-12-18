# AHU AIO Prism UI refresh

Visual reference: [FlClash v0.9.6](https://github.com/concord-net/FlClash/releases/tag/v0.9.6), specifically the Home shell and dashboard surface hierarchy. The release pins a Prism UI Git submodule; this app keeps the published Prism UI 0.1.3 dependency and adapts the design with the stable public API. No FlClash application code or assets are copied.

- Compact windows use the original Prism dock with only one bottom safe-area owner; wide windows show the Prism sidebar and a separate canvas. The wide shell supports keyboard traversal and preserves tab state.
- Micro academic, university academic, campus card and settings destinations get consistent page gutters, a readable page-width cap, overview hierarchy and responsive two-column summaries where appropriate.
- Surface levels and controls use Prism for Prism mode. Existing Material 3 and Miuix settings and business logic are not migrated or replaced.
- Refresh, date selection, notices, payment/recharge routes and account state are unchanged. The overview labels do not manufacture live account balances, schedules, or alerts.
