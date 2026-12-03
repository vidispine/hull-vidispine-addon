---
name: release
description: Release a hull-vidispine-addon version - bump Chart.yaml, get fixes onto release-X.Y and master, run the Azure DevOps release pipeline 718, and verify the GitHub release, the chart index and the cr.vidinet.net/hull/hull-integration image. Use when asked to release, publish, bump the version, cut a patch, or backport/cherry-pick a fix to a release line.
---

# Releasing

One version number covers the chart and the image: `version` in `hull-vidispine-addon/Chart.yaml`.
The release pipeline replaces `<HULL-VIDISPINE-ADDON-VERSION>` in `hull-vidispine-addon.yaml` with it and
tags the image `cr.vidinet.net/hull/hull-integration:<version>`.

## 1. Get the change on the release line

- Look at the last `hull-vidispine-addon-*` tags for the next patch:
  `gh release list -R vidispine/hull-vidispine-addon --limit 10`. Release lines are maintained in
  parallel (e.g. 1.36.x and 1.37.x).
- Fixes for a line go to `fixes-X.Y` (or a branch from `release-X.Y`), then a PR into `release-X.Y`. The
  same change goes to `master` by PR or `git cherry-pick -x`, so master never falls behind.
- Bump `Chart.yaml` `version` in its own commit: `chore: bump version to X.Y.Z`. `appVersion` stays `X.Y`.
  On `master`, the version equals the newest line's version.
- Renovate PRs (image tags, Dockerfile) merge to `release-X.Y` automatically but release nothing. A
  release with only dependency updates still needs a bump PR.
- Every PR needs the green `vidispine.hull-vidispine-addon.gated` check (pipeline 719).

## 2. Run the release pipeline

Pipeline `vidispine.hull-vidispine-addon.release`, ID 718, project `VPMS3 CrossCutting`. Run it **on
`release-X.Y`** after the merge. Running a pipeline is outward-facing: confirm with the user first, then
use `mcp__azure-devops__pipelines_run` or the ADO UI.

| Parameter | Default | Use |
| --------- | ------- | --- |
| `RunTests` | false | true runs Gauge against a short Helm matrix first. |
| `DevNoChartPush` | false | true: image tag `:dev` (overwritten every time), chart packaged but not published. For trying out an image. |
| `addDockerProvenanceMode` / `addDockerSBOM` | off | Experimental Docker attestations, see README. |
| `DockerRegistry(ServiceConnection)` | `cr.vidinet.net` | Leave as is. |

The pipeline builds and pushes the image, then runs `helm lint` and `cr package`. Unless
`DevNoChartPush`, it runs `cr upload` to the GitHub release `hull-vidispine-addon-X.Y.Z` on
`vidispine/hull-vidispine-addon` and `cr index --push` to `gh-pages`. `cr upload` is `|| true`, so an
existing release does not fail it. **Rerunning a version overwrites the image tag.**

## 3. Verify

```bash
gh release view hull-vidispine-addon-X.Y.Z -R vidispine/hull-vidispine-addon
helm repo add hull-vidispine-addon https://vidispine.github.io/hull-vidispine-addon && helm repo update
helm search repo hull-vidispine-addon --versions | head
```

Check the build result with `mcp__azure-devops__pipelines_build` (`definitions: [718]`). The image exists
when `docker manifest inspect cr.vidinet.net/hull/hull-integration:X.Y.Z` succeeds (needs registry login).
