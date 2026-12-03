---
name: test
description: Test hull-vidispine-addon chart changes - render a Gauge test case with plain helm, run the Gauge suite, add a spec or case, and diagnose a failed gated Azure DevOps build (pipeline 719). Use after any change to templates/*.tpl, hull-vidispine-addon.yaml or files/test, or when the gated check on a PR is red.
---

# Testing the addon

The Gauge suite in `hull-vidispine-addon/files/test/HULL` only **renders** templates with
`helm template` and asserts on the objects. It never runs `Installer.ps1` or the image (see
"Installer changes" below).

## How a test case renders

`step_impl/tools.py` copies `sources/charts/hull-test` (with its pinned `charts/hull-<ver>.tgz`), the
case folder `sources/cases/<case>/` and the addon's `Chart.yaml`, `values.yaml` and `templates/` into
`test_execution/` (gitignored), then runs:

```
helm template <chart> --name-template release-name \
  -f hull-vidispine-addon.yaml -f <suite>.values.hull.yaml ... -f basic.values.hull.yaml -f <values_file>
```

- `<case>` is the lowercased kind (`job`, `secret`, ...). Suites come from the spec
  (`including suites "pod,customcacertificates"`). `basic` is always added last.
- In suite files `<OBJECT_TYPE>` becomes the case name. In suite files and `hull-vidispine-addon.yaml`,
  `helm.sh/hook` becomes `safe`, so specs assert on `metadata§annotations§safe`.
- `Expected number of "N" objects were rendered` counts only objects of the spec's kind.
- Keys in step texts use `§` as path separator: `spec§template§spec§containers§0§args`.

## Fast loop without Gauge

`render.sh` in this skill folder does the same with only `helm`:

```bash
bash .claude/skills/test/render.sh job pod            # job.spec setup: 24 Jobs
bash .claude/skills/test/render.sh secret             # secret.spec: 11 Secrets
bash .claude/skills/test/render.sh <case> <suites> <values-file> <out-dir>
```

It prints the object counts per kind and the path of `rendered.yaml`. Compare with the spec's
expectations. Check the rendering with both Helm 3 and Helm 4 if the change touches unset/empty values
or `Chart` fields.

## Full Gauge run

Needs Linux or WSL (the runner calls `python3`), Gauge in the `GAUGE_VERSION` of `azure-pipelines-test.yml`
and `pip install -r requirements.txt`:

```bash
cd hull-vidispine-addon/files/test/HULL
gauge run -p specs                 # all specs, parallel
gauge run specs/job.spec           # one spec
```

## Adding a test

- New assertions: add a scenario (`## ...`) to the matching `specs/<kind>.spec`. Reuse the steps in
  `step_impl/tools.py` and the concepts in `specs/concepts/*.cpt`.
- New case: `sources/cases/<case>/values.hull.yaml` (plus `files/` if needed) and
  `specs/<kind>.spec` starting with `* Prepare default test case for kind "<Kind>"`.
- Show that the test catches the bug: it fails on the old template and passes on the new one. Say so in
  the PR.
- When an object is added to every render (e.g. a new hook object), update the `Expected number` lines.

## Installer changes

`Installer.ps1` and `GetSbomLicense.ps1` have no automated tests. Exercise the changed path with
`pwsh` against a mock HTTP endpoint (or a real system) and list what ran in the PR. In a cluster,
`hull.config.general.data.installation.config.debug.debugInstallerScript: true` runs the script from the
`hull-install` ConfigMap. First copy `images/hull-integration/Installer.ps1` into its `Installer.ps1` inline
placeholder, then edit that entry without rebuilding the image. `docker buildx build
--file images/hull-integration/Dockerfile images/hull-integration` checks the image builds, as the gated
pipeline does.

## Red gated check

1. Find the build: `mcp__azure-devops__pipelines_build` `list`, project `VPMS3 CrossCutting`,
   `definitions: [719]`, branch `refs/pull/<PR>/merge`. For a pipeline on a personal fork, ask the user
   for its ID.
2. `get_status`, then `mcp__azure-devops__pipelines_build_log` for the failing step. Each Helm version is
   its own step `gauge test against helm v<x>`.
3. Known causes (README "Troubleshooting"): Gauge download empty URL / rate limit, which is transient:
   re-run. `pip` conflicts with OS packages. Incompatible `protobuf`: adjust `requirements.txt`
   (Renovate does not update `files/test`).
