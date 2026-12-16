---
status: mitigated
status-description: "Use the cached default output; rebuilt ISO and hardware behavior remain unverified"
---

# Gufo release output misses the upstream binary cache

## Problem

Full ISO builds compiled Gufo locally despite an active, trusted Gufo Cachix
cache. Switching the source from main to the `v0.40.0` release tag did not
avoid compilation. The package version alone does not identify a cached Nix
output: source, dependencies and package options determine the store path.

The setup selected `gufo.packages.x86_64-linux.release`, while the upstream
Linux packaging workflow builds `.#default` and enables uploads to Gufo
Cachix outside pull requests. Its workflow variant named `release` does not
mean it builds the flake output named `release`.

## Evidence from 2026-12-07

- GitHub tag `v0.40.0` points to
  `37f2000f4a46aea9a63e481c1fa26c7b014d4f21`, matching our lock.
- All four Gufo dependencies, including their source hashes, match the
  upstream release's `flake.lock`.
- Our revision override produces the same store path as the corresponding
  upstream output. It does not cause the observed cache miss.
- Release output `7h8rn8dprfpc4fp0gnibralw2h15k36i-gufo-0.40.0`:
  Gufo Cachix `.narinfo` request returned HTTP 404.
- Default output `cgpk6vxyixicd190ycp333cnn8qxihg1-gufo-0-unstable-37f2000`:
  Gufo Cachix `.narinfo` request returned HTTP 200.
- The official `v0.30.0` release output
  `bxi6xdq0yaibfkfh65398jphswg2xy2l-gufo-0.30.0` also returned HTTP 404.
- For the `v0.40.0` release output, `cache.nixos.org` returned 404 and
  `nix-community.cachix.org` returned 403. The latter does not establish
  whether the output exists there. No additional Gufo cache was found.

An absent `.narinfo` establishes a miss for that exact output, not the
absence of every build of the source commit or version.

## Mitigation and tradeoff

`modules/generative-ai/gufo.nix` now selects the upstream `default` output,
retaining the revision override needed for offline composition. A focused
evaluation confirmed that the normal input produces the cached default path.
At the time of this evidence the source was pinned to `v0.40.0`, and the
`0-unstable-37f2000` package name is upstream's default-output naming, not
evidence of a different commit.

This is not merely a version-label change: the `release` output sets
`extensionsFromLock = true` and the release version, whereas `default`
builds the extensions it finds. We accept this selection to reuse the
upstream cache. The final offline ISO's cache reuse and hardware behavior
have not yet been verified; the normal-input evaluation alone proves neither.

The input declaration still follows main. The input was later refreshed to
`v0.41.0` (`06aea4c`) on 2026-12-11 (`a3aaa25`); the module still selects the
default output. Cache reuse for the `v0.41.0` output has not been rechecked.

A subsequent ordinary `nix flake update` can replace the release pin;
automatic latest-stable release tracking is a separate, unimplemented task.

## References

- [Upstream Linux build workflow at v0.40.0](https://github.com/gufo-org/gufo/blob/v0.40.0/.github/workflows/linux-build.yml#L177-L186)
- [Upstream output definitions at v0.40.0](https://github.com/gufo-org/gufo/blob/v0.40.0/flake.nix)
- [Cached default output metadata](https://gufo.cachix.org/cgpk6vxyixicd190ycp333cnn8qxihg1.narinfo)
