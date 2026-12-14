---
status: closed
status-description: "Superseded by Tridactyl with a managed tridactylrc; Vimium policy support remains unresolved upstream"
---

# Provision the Vimium shortcut on new installations

The setup now uses [Tridactyl](../../README.md) instead of Vimium. The rest of
this issue records the original limitation and what would be needed to revisit it.

## Problem

The setup installs Vimium from a local, signed XPI, but `map c passNextKey`
still has to be set manually in each fresh Firefox profile. Vimium 2.4.2
reads custom mappings from its extension storage, not from Firefox policies.
Upstream tracks policy support in [vimium#4600] and [PR #4817].

## Why the Home Manager profile is not enough

[`modules/firefox/home.nix`](../../modules/firefox/home.nix) already manages
Firefox's `default` profile. In the pinned Home Manager version,
`programs.firefox.profiles.default.extensions.settings` writes to
`browser-extension-data/<add-on-id>/storage.js`. Vimium 2.4.2 reads
`keyMappings` via [`storage.sync`], which is a separate storage area. It works
locally without a Mozilla account, but this Home Manager option does not
populate it.

## Planned integration

Once a released Vimium version supports managed storage, add `keyMappings`
under Firefox's `3rdparty.Extensions` policy in
[`modules/firefox/default.nix`](../../modules/firefox/default.nix), alongside
the existing installation policy. This can work offline without modifying
Firefox's internal profile database. Under the current [PR #4817] design,
the policy would lock the entire custom-mappings setting, not supply an
editable default. Verify that behavior against the release before enabling it.

## Previous workaround

Add `map c passNextKey` under **Vimium Options → Custom key mappings**.
Firefox Sync requires a Mozilla account and network access, so it does not
meet the offline installation goal. Do not seed Firefox's internal profile
database as a workaround.

## Acceptance criteria

- [ ] Once a released Vimium version supports policies, configure
  `map c passNextKey` through `3rdparty.Extensions` in
  `modules/firefox/default.nix`.
- [ ] On a fresh Desktop installation, verify that the mapping works on first
  Firefox launch without a Mozilla account, network access, or manual setup.
- [ ] Separately, on YouTube, verify that `c` then `f` toggles fullscreen,
  `c` then `c` toggles captions, and `f` alone still opens link hints.

[vimium#4600]: https://github.com/philc/vimium/issues/4600
[PR #4817]: https://github.com/philc/vimium/pull/4817
[`storage.sync`]: https://github.com/philc/vimium/blob/v2.4.2/lib/settings.js#L104-L114
