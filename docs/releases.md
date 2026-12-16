# Releases and versioning

[Project overview](../README.md).

Releases are marked with annotated Semantic Versioning tags
`vMAJOR.MINOR.PATCH` on tested commits. Tags are human-readable release
markers; dependency pins remain in `flake.lock`, which must be committed with
the tagged tree.

- **Major:** breaking change for installed systems or configuration users.
- **Minor:** backwards-compatible feature, module or profile.
- **Patch:** backwards-compatible bug fix or maintenance change.

`system.stateVersion` is independent of these release versions.

## Changelog

`CHANGELOG.md` is written for users: each release summarizes notable
user-visible changes, important limitations and migration or breaking-change
notes. It is curated prose, not a generated commit list; the Git history
already records every technical commit. A language model may help draft an
entry from the commit range and diff, but the result must be reviewed for
accuracy and usefulness before committing.

For each release:

1. Add a new version section to `CHANGELOG.md` with the date and a concise
   summary of user-relevant changes.
2. Commit the changelog together with any release metadata.
3. Create an annotated tag on the tested commit, for example
   `git tag -a v0.2.0 -m "Release v0.2.0"`.

Push a tag explicitly if it should be published, for example
`git push origin v0.2.0`. `nix flake update` does not move existing tags or
project commits.

## ISO version.txt

Every live ISO contains `/version.txt` with:

1. the NixOS label,
2. the full project Git revision,
3. when a release tag is reachable, `git describe --tags --dirty --match 'v[0-9]*'`.

The third line shows the exact release tag, or `vX.Y.Z-N-g<commit>` for a build
after a tag, with `-dirty` for local modifications. The `v[0-9]*` match ignores
the local `nixos-install` tag. Without a reachable release tag the third line
is omitted.
