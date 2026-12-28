# Aqua per-application version policy

## Goal

Aqua lets users choose the version policy for each application independently. Percent does not force all applications to track one distribution-wide release cadence.

Examples:

- Browser A follows the newest supported upstream release.
- Editor B is pinned to a specific version.
- Tool C follows a named upstream channel.
- Application D uses a version from a selected package source.

## Version policy model

Each installed application should have an explicit, inspectable policy:

| Policy | Meaning |
|---|---|
| `latest` | Select the newest version available from the chosen trusted source |
| `track:<name>` | Follow a source-defined track such as stable, beta, or testing |
| `pin:<version>` | Keep one exact version until the user changes the pin |
| `source:<name>` | Restrict selection to a named source or repository |

The exact command syntax and supported policy names are implementation decisions for the Aqua project. This document defines behavior, not a finalized CLI.

## Required behavior

1. Show available versions, source, architecture, release date, and relevant compatibility information before installation.
2. Keep the chosen policy per application; changing one application's policy must not silently change another's.
3. Record the selected version and source so the installed state can be reproduced.
4. Never silently upgrade a pinned application.
5. For a `latest` policy, notify the user when a newer version is available and ask before applying it. No silent background replacement.
6. Resolve dependencies and conflicts before changing the installed application.
7. Provide a transaction summary and a recovery path when an update fails.
8. Warn about unsupported, withdrawn, or known-vulnerable versions instead of presenting them as ordinary recommendations.
9. Verify signatures or checksums using trusted source metadata; do not treat an arbitrary download URL as trusted.
10. Support an inspectable per-application lock/state record.

## Isolation and storage

Aqua must not assume that every upstream application can safely be installed by extracting files over the system. The implementation needs source adapters and an isolation strategy that prevents conflicting application versions from overwriting shared system files.

Where practical, immutable or content-addressed application payloads should be shared between versions and applications. Identical objects should be stored once. Old versions remain only while referenced by an installed application, a user pin, or a retained rollback generation.

Garbage collection must:
- show a dry-run estimate before deletion;
- preserve currently installed and explicitly pinned versions;
- preserve versions referenced by retained rollback generations;
- remove only unreachable objects;
- support configurable retention;
- never delete user data as part of application cleanup.

## Sources and trust

Aqua may integrate Debian packages, Percent repositories, PUR recipes, and supported upstream distribution formats, but these sources have different trust and update properties. Each source must declare its provenance, signature/checksum model, architecture support, dependency model, and update mechanism.

PUR recipes are build instructions, not automatically trusted binary packages. Builds should be isolated, reviewed, and reproducible where feasible.

## Current implementation status

The separate Aqua 0.6.1 project currently provides an APT/dpkg frontend with package inspection, repository inspection, simulated transaction previews, interactive confirmation, and package hold/unhold commands. It does not yet provide the cross-source per-application policy engine described above.

The following remain unimplemented: independent source/channel policies, a version lock format spanning multiple sources, isolated application payloads, content-addressed storage, and application-level rollback. This document is a target specification, not a claim that those features ship today.
