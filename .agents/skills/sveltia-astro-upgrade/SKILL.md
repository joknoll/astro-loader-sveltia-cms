---
name: sveltia-astro-upgrade
description: Propose and verify dependency upgrades or migrations for astro-loader-sveltia-cms, Sveltia CMS, Astro, or the workspace Vite toolchain. Use when comparing versions, reviewing dependency PRs, or staging an upstream migration.
---

# Sveltia and Astro upgrades

The deliverable is a reviewable PR proposal. Never merge, tag, publish, or weaken the required checks. Leave release versioning and approval to the maintainer. Run commands from the repository root.

## Isolate the upgrade

1. Record the current commit, Node and package manager versions, the resolved versions in `pnpm-lock.yaml`, the Astro peer range, and the exact candidates. Check [Sveltia's documentation inventory](https://sveltiacms.app/llms.txt), [Astro content collections](https://docs.astro.build/en/guides/content-collections/), both projects' release and migration notes, and [the support matrix](../../../docs/compatibility.md).
2. Start with a frozen install and a passing baseline. Isolate editor changes from Astro and Vite changes. For a combined upgrade, run baseline, candidate Sveltia on baseline Astro, candidate Astro on baseline Sveltia, then both candidates. Pin exact candidate versions. `bash scripts/check-cms-browser.sh --candidate VERSION` trials Sveltia in a temporary workspace without changing the checkout.
3. If pnpm reports `ERR_PNPM_MINIMUM_RELEASE_AGE_VIOLATION`, record the registry publish time and earliest retry time in UTC. Do not commit an automatically added `minimumReleaseAgeExclude` entry or weaken the gate. Report any isolated trial as provisional and rerun the required checks after the cutoff.

## Prove compatibility

4. Follow [required CI](../../../.github/workflows/ci.yml): `vp install --frozen-lockfile`, `vp check`, `vp test --run`, `vp run build`, and `vp run --filter example build`. Pack with `vp pm pack --out "$artifact"` to an absolute path outside the checkout. Run `bash scripts/check-packed-consumer.sh "$artifact"` at the Astro peer floor and locked workspace version with plain npm and strict pnpm. Use the [compatibility probes](../../../.github/workflows/compatibility.yml) for the newest Astro in the peer range and extra browser and adapter coverage.
5. Run `bash scripts/check-cms-browser.sh --archive "$artifact"` for the credential-free Chromium round trip. For a major editor upgrade, open the built admin with a representative pre-upgrade config and its migrated version, using a disposable `test-repo` backend. Record options that prevent startup and their replacements. A green Astro build does not prove the editor starts.
6. Replay old CMS files without rewriting them. Capture representative candidate saves via `CMS_BROWSER_FIXTURE_DIR` and compare their exact bytes with the old fixtures. Assert IDs and counts, values, generated types, rendered content, and assets in a packed consumer. For loader config or transform changes, compare a warm rebuild after changing only the config with `astro build --force`.
7. Report the locked, candidate, and fresh-install combinations separately. `bash scripts/check-cms-browser.sh --published` installs the integration from npm's `latest` tag in a fresh project, lets npm resolve its Sveltia range, and keeps Astro fixed at the installed workspace version. This is a scheduled compatibility probe, not evidence for the PR's tarball.

## Hand off the PR

8. Review the diff for changed config, IDs, output types or storage, and compatibility impact. Keep major migrations separate from routine dependency updates. Record exact version combinations, results, artifact or job links, and any failed, skipped, blocked, or unverified cases. A credential-free save or sign-in screen does not verify live provider authentication or Git writes.
9. Leave merge, tag, and publish decisions to the maintainer. Link the [release runbook](../../../docs/releases.md), including the dry run and registry verification, rather than treating a successful upgrade check as release authorization.
