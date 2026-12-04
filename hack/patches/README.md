# Backported upstream fixes

`.github/actions/setup` applies every `<version>/*.patch` here, in name order, to the
upstream checkout of that release before the build. Only commits that are already on
upstream's main branch go here, and only when a release does not build or work
without them; each file starts with the upstream commit it comes from. Remove a
version's directory when no release needs it anymore.

| Release | Patch | Why |
| --- | --- | --- |
| v2.1.0 | `0001-close-range-musl.patch` (upstream 9e73fd8) | the libc crate has no `close_range()` for musl targets |
