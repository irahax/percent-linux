# Percent releases and versioning

## Hybrid release model

Percent uses a hybrid release model. The operating-system foundation is delivered through named Percent releases built on a curated Debian base; application versions and update policies can be selected independently. Percent therefore has a platform release identity without forcing every installed application to follow one upstream cadence.

A user can select the version policy independently for each application through Aqua. For example, one application can follow its newest upstream release while another remains pinned to an exact version selected by the user. Aqua must show the source, version, and update policy before applying a change.

Percent release labels describe the platform's release maturity and type; they do not force every application to use the same upstream version.

## Release channel codes

| Code | Meaning | Description |
|---|---|---|
| U | Unstable | Early or less-validated release channel |
| T | Testing | Candidate undergoing validation |
| S | Stable | Validated release channel |

## Release type codes

| Code | Meaning | Description |
|---|---|---|
| N | New | A release introducing a new generation or substantial changes |
| L | LTS | A release with a defined long-term maintenance commitment |
| M | Mini | A release with a comparatively limited scope of changes; it does **not** mean a smaller or stripped-down operating system |
| B | Best | A curated release emphasizing a selected set of capabilities |
| P | Popular | A release curated around commonly requested choices |

The channel and type are independent labels. The current platform release is Percent 0.1 (Astraea); channel and type codes should only be attached to a release when its metadata and release notes explicitly declare them. In general, `U N` means an Unstable-channel New release, while `S L` means a Stable-channel LTS release.

A label is not a substitute for a published support policy. In particular, LTS releases must document their maintenance window, security-fix policy, and end-of-life date.

## Numeric version

Percent uses `MAJOR.MINOR.PATCH`:

- **MAJOR:** a major platform or compatibility boundary change.
- **MINOR:** a feature or capability release.
- **PATCH:** a corrective release with no intended feature-level change.

The release page should publish the label, release notes, supported hardware baseline, supported desktop sessions, upgrade notes, and rollback notes.

## Application versions are independent

Aqua owns per-application version selection. The selected Percent release does not automatically dictate the version of every application.

Aqua's intended policies include:

- Follow the newest available upstream version.
- Follow a named upstream channel or track, where the source provides one.
- Pin an exact version.
- Select a version from a supported package source.
- Change or clear the policy at any time, subject to dependency and compatibility checks.

Aqua must not silently replace a pinned version. It must explain when a selected version is unavailable, withdrawn, vulnerable, or incompatible.

## Update experience

Installing a newer Percent system release must not require reinstalling the operating system. System updates are presented as explicit, reviewable transactions. Users are notified of available updates and choose when to apply them; updates must not be silently applied in the background.

The update flow is intended to stage changes, validate the resulting system, preserve a bootable previous generation, and provide a recovery path. These capabilities are design requirements, not claims that the current bootstrap milestone already implements them.
