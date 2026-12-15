# Changelog

<!--
Do not add changelog entries here directly. This changelog is managed by
Towncrier; add fragments under changelog.d/ instead.
-->

<!-- towncrier release notes start -->

## v0.2.0-dev

### 🚀 New components 🚀

- Add the `session` and `app` namespaces, moved together from the core semantic
  conventions because `app.crash` references `session.id`: the `session.*` and
  `app.*` attributes, the `session-id` attribute group, the `app` entity and
  the `session.start`, `session.end`, `app.crash`, `app.screen.click`,
  `app.widget.click` and `app.jank` events. Core deprecates them in favor of
  this registry in
  [open-telemetry/semantic-conventions#4306](https://github.com/open-telemetry/semantic-conventions/pull/4306).
  ([#48](https://github.com/open-telemetry/semantic-conventions-client-side/pull/48))
- Add the `device` namespace, moved from the core semantic conventions: the
  `device.*` attributes, the `device` attribute group in place of the entity
  core removed, and the `device.app.lifecycle` event. Core deprecates them in
  favor of this registry in
  [open-telemetry/semantic-conventions#4308](https://github.com/open-telemetry/semantic-conventions/pull/4308).
  ([#51](https://github.com/open-telemetry/semantic-conventions-client-side/pull/51))
- Migrate the remaining `browser` namespace definitions from core: the
  `browser.brands`, `browser.platform`, `browser.mobile`, `browser.language`,
  `browser.document.url.full` and `browser.web_vital.*` attributes, the
  `browser.web_vital` event and the `browser.document` entity.
  ([#62](https://github.com/open-telemetry/semantic-conventions-client-side/pull/62))

### 💡 Enhancements 💡

- Pin the core semantic conventions dependency to a commit that excludes the
  deprecated browser definitions, until core releases them.
  ([#49](https://github.com/open-telemetry/semantic-conventions-client-side/pull/49))

### 📚 Clarifications 📚

- Clarify that `browser.resource_timing.worker_start` includes service worker
  startup time and can be zero when timing-allow checks fail.
  ([#50](https://github.com/open-telemetry/semantic-conventions-client-side/pull/50))


## v0.1.0-dev

### 🚀 New components 🚀

- Add the `browser.console`, `browser.navigation`, `browser.navigation_timing`
  and `browser.resource_timing` events and their `browser.*` attributes.
  ([#14](https://github.com/open-telemetry/semantic-conventions-client-side/pull/14))
- Add `enduser.id` and `enduser.pseudo.id`, moved from the core semantic
  conventions with their types, examples and PII warnings unchanged from core
  v1.44.0. Core deprecates them in favor of this registry in
  [open-telemetry/semantic-conventions#4238](https://github.com/open-telemetry/semantic-conventions/pull/4238);
  the already-deprecated `enduser.role` and `enduser.scope` stay in core.
  ([#33](https://github.com/open-telemetry/semantic-conventions-client-side/pull/33))
