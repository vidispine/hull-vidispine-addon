---
name: renovate
description: Change or troubleshoot the self-hosted Renovate setup of hull-vidispine-addon - renovate.json, .github/workflows/renovate.yml (run options, auto-approve job), the update-checksum.sh postUpgradeTask, and tracking a new dependency in a Dockerfile or hull-vidispine-addon.yaml. Use for Renovate PRs that are missing, not auto-merged, red or wrong, or when adding/limiting an updated version.
---

# Renovate

Reference: README sections "Update with Mend Renovate" ff. in `hull-vidispine-addon/README.md`. This skill
lists what you must not get wrong.

## Moving parts

- `.github/workflows/renovate.yml`: scheduled Mon-Fri 02:37 UTC on `SCHEDULED_BASE_BRANCHES`
  (default branch plus the maintained `release-X.Y`), plus `workflow_dispatch` with inputs (dry run, base branches,
  PR mode, auto-merge, unique branch prefix, recreate). Job `renovate` runs as a GitHub App, in the
  environment `renovate-vidispine-content-wf`, with secrets `APP_ID`, `APP_PRIVATE_KEY` and
  `VIDINET_REGISTRY_*`. Job `approve` uses a second app (`APPROVER_APP_*`).
- Scheduled runs make one grouped PR per base branch with auto-merge. GitHub merges after the required
  gated check passes, once `approve` has approved.
- `approve` approves only if: all files match `ALLOWED` (the Dockerfile, `hull-vidispine-addon.yaml`,
  `renovate.yml`), every commit is by the Renovate bot, committed by `web-flow` and verified, and the head
  did not move. Anything else is a `::warning::` or `::error::` and needs a manual review. **When Renovate
  starts updating a new file, add it to `ALLOWED` and to the README list.**
- `renovate.json` is **always read from the default branch** (`master`), even for runs on
  `release-X.Y`. `update-checksum.sh` runs from the branch being updated. So test config changes on a
  fork whose own `master` carries them (README "Create GitHub Fork for Renovate Workflow Edits").
- Renovate ignores `**/files/test/**`.

## Tracking a dependency

- Image tag in `hull-vidispine-addon.yaml`: a comment line
  `# renovate: datasource=docker depName=cr.vidinet.net/<repo>` directly above `tag:`.
- Tool in a Dockerfile: `# renovate: datasource=github-releases depName=<owner>/<repo>` directly above
  `ARG <NAME>_VERSION=`. If the download is verified, add `ARG <NAME>_CHECKSUM=`, a `case` in
  `.github/renovate/update-checksum.sh`, and the depName in the `postUpgradeTasks` rule of
  `renovate.json`. Never run the hook for deps without a checksum: an empty version aborts the run.
- Version ranges are set in `packageRules`. Majors are blocked globally. Patch-only uses
  `allowedVersions: "/^{{major}}\\.{{minor}}\\./"`, not `separateMinorPatch`. `ubuntu` takes only new
  `noble-<date>[.n]` tags with their digest, never a digest-only update.
- `cr.vidinet.net/**` images have no `minimumReleaseAge`; everything else waits 2 days.
- Validate before pushing. This downloads Renovate, so ask first (CLAUDE.md). Use the version the
  workflow runs, never a version written here: `bash .claude/skills/renovate/renovate-image.sh` prints
  `<tag> <version> <created> <age in days>`, e.g. `44 44.264.1 2026-11-26T15:39:16Z 7`. Pass no file
  argument, so `renovate.json` is checked as repository config, not global config. Like
  `minimumReleaseAge`, take only versions at least 2 days old:
  - Docker (preferred, isolated), if the age is 2 or more:
    `docker run --rm -v "$PWD:/usr/src/app" -w /usr/src/app ghcr.io/renovatebot/renovate:<version> renovate-config-validator --strict`.
    Younger: use the npx variant, which picks an older version itself. In Git Bash, prefix
    `MSYS_NO_PATHCONV=1` and use `$(pwd -W)`.
  - npx: `npx --yes --min-release-age=2 --package renovate@<tag> -- renovate-config-validator --strict`.
    `min-release-age` (days) needs a recent npm (tested with 11.17; `npm config ls -l` must list it).
    Older npm: `--before=<date>`.

## Diagnosing a run

1. `gh run list -R vidispine/hull-vidispine-addon --workflow renovate.yml --limit 5`, then
   `gh run view <id> --log-failed`.
2. Step "Check Renovate report" fails on: a non-zero Renovate exit, branch result `error`, or
   `artifactErrors` (often `update-checksum.sh`: release asset name changed, or no checksum). Soft issues
   only show as warnings.
3. The JSON report is the run artifact `renovate-report`: `gh run download <id> -n renovate-report`.
4. A PR that is open but not merged: read the `approve` job log for the reason, then the gated check on
   the PR.
5. To re-test a closed update, dispatch manually with `recreate_when: always` and/or
   `add_unique_branch_prefix: true`. Use `dry_run: true` for logs only.
