# hull-vidispine-addon

Helm chart that adds Vidispine-specific functionality to product charts built on
[HULL](https://github.com/vidispine/hull). Product charts (VidiCore, AuthService, ConfigPortal,
MediaPortal, VidiFlow apps, ...) depend on it. It provides:

- the `hull-install` (pre-install/upgrade hook) and `hull-configure` (post-install/upgrade hook,
  off by default) Jobs. They run `Installer.ps1` in the `hull-integration` image and create, update
  or delete entities over REST in VidiCore, AuthService, ConfigPortal or any other endpoint;
- `hull-database` ServiceAccount/Job templates for DB migrations;
- library templates `hull.vidispine.addon.library.*` and transformations `hull.vidispine.addon.*`.

The user documentation is [hull-vidispine-addon/README.md](hull-vidispine-addon/README.md): the
installation spec (Config/Endpoint/Subresource/EntitySpec tables), the library functions, the
pipelines and Renovate. Read the relevant section there before you change anything.

## Layout

| Path | Content |
| ---- | ------- |
| `hull-vidispine-addon/hull-vidispine-addon.yaml` | The addon as HULL values: predefined endpoints/subresources, hook objects, `installation.yaml` ConfigMap rendering, tool image tags. Consumers and tests apply it as a values file (`-f`). |
| `hull-vidispine-addon/templates/_library.tpl`, `_transformations.tpl` | Named templates used through HULL `_HT/` and `_HT!` transformations. |
| `hull-vidispine-addon/Chart.yaml` | Chart version = release version = `hull-integration` image tag. |
| `hull-vidispine-addon/files/test/HULL` | Gauge (Python) test project: `specs/*.spec`, steps in `step_impl/tools.py`, cases in `sources/cases/<case>/`, test chart `sources/charts/hull-test` with a pinned `hull-<ver>.tgz`. Excluded from the chart by `.helmignore`. |
| `images/hull-integration/` | Ubuntu + PowerShell + ORAS image: `Installer.ps1` (the engine) and `get-custom-scripts/GetSbomLicense.ps1` (pulls the Mend SBOM license attached to the chart via ORAS). |
| `.github/workflows/gated.yml`, `release.yml`, `test.yml` | GitHub Actions: the PR check `Gated`, the release, the shared Gauge job. They replace `azure-pipelines*.yml`. |
| `azure-pipelines*.yml` | Azure DevOps: gated test, release, shared test template. Run until the switch to GitHub Actions. |
| `.github/workflows/renovate.yml`, `renovate.json`, `.github/renovate/update-checksum.sh` | Self-hosted Renovate on GitHub Actions. |

For HULL itself (`hull.objects.*`, `_HT` syntax, schema, error codes) use the HULL plugin:
`/plugin install hull --marketplace vidispine/hull` (see the HULL repo's `hull/files/doc/agent_tools.md`).
Its MCP server runs `python3` with PyYAML and jsonschema. On Windows, without a `python3` on PATH, only
the skill works.

## Repositories and branches

- The repository is `vidispine/hull-vidispine-addon` (public). PRs always target it. Checkouts differ per
  developer, so check `git remote -v` instead of assuming remote names:
  - from a personal fork: push to the fork, PR from `<fork-owner>:<branch>` to the upstream base branch
    (`gh pr create -R vidispine/hull-vidispine-addon --head <fork-owner>:<branch>`, or on GitHub);
  - directly from `vidispine`: push a branch there, PR within the repo.

  A fork's `master`, `release-X.Y` and `fixes-X.Y` may lag behind upstream; compare with the upstream branch.
- `master`: newest version line. `release-X.Y`: maintained lines that releases are built from.
  `fixes-X.Y`: collects fixes, then goes to `release-X.Y` by PR. A fix also lands on `master`, as a PR or
  cherry-pick (`(cherry picked from commit ...)`).
- `X.Y` follows HULL and the Kubernetes minor (1.37 ↔ HULL 1.37 ↔ K8s 1.37). Bump the patch in
  `Chart.yaml` in its own commit: `chore: bump version to X.Y.Z`.
- Commit style: `fix(library): ...`, `fix(installer): ...`, `feat(library): ...`, `ci: ...`. Renovate uses
  `chore(deps): ...`. PR bodies say the problem, before/after and **how it was tested**.

## CI

Azure DevOps org `arvato-systems-dmm`, project `VPMS3 CrossCutting`, folder `\HULL`. The `azure-devops`
MCP tools read definitions, builds and logs.

| Pipeline | ID | YAML | Runs |
| -------- | -- | ---- | ---- |
| `vidispine.hull-vidispine-addon.gated` | 719 | `azure-pipelines-gated.yml` | Each PR to `master`/`main`/`release-*`. Required check on GitHub. Gauge against the Helm matrix, then a no-push image build. |
| `vidispine.hull-vidispine-addon.release` | 718 | `azure-pipelines.yml` | Manually, see the `release` skill. |
| `vidispine.hull-vidispine-addon.test` | 720 | | Unused since 2021. |

Developers may have their own pipelines on these YAMLs for their forks. Ask the user for their IDs;
never run another person's pipeline.

GitHub Actions workflows replace these pipelines. Until the switch, both run:

| Workflow | Runs |
| -------- | ---- |
| `gated.yml` | Each PR to `master`/`main`/`release-*`. One Gauge job per Helm version, the no-push image build, and the job `Gated` that sums them up for the branch protection. |
| `release.yml` | Manually on the release branch (Actions > Release > Run workflow). Needs the environment `release` with the push credentials of `cr.vidinet.net`. |
| `test.yml` | The Gauge job, called by both. |

The Helm 3 and 4 version matrix lives in `.github/workflows/gated.yml` and `release.yml`, and in
`azure-pipelines-gated.yml` and `azure-pipelines.yml` while those still run. Keep them in sync.

## Rules

- **Helm 3 and 4**: templates must render with both. Helm 4 drops keys with empty values and capitalizes
  `Chart` fields. Use `dig`/`hasKey`/`default`, never assume an unset key exists.
- **Docs with code**: a change in behaviour or a new option updates the README table or library section in
  the same PR.
- **Gauge renders only.** It never runs `Installer.ps1` or the image. For installer changes, test against
  a mock or a real endpoint and say so in the PR. To debug in a cluster without a new image, see "Installer
  changes" in the `test` skill (`debugInstallerScript` needs the script copied into the ConfigMap first).
- **Ordering**: endpoint/subresource keys carry numeric prefixes (`10_vidicore`, `20_clients`) because
  processing follows key order. An override must use the exact key with its prefix.
- **No secrets in `installation.yaml`**: it is a ConfigMap that the `view` role can read. Credentials come
  from the `auth` Secret as env vars (`${env:NAME}` in config).
- **Size**: a release manifest must stay under ~1.5 MB. Large source files go to
  `files/hull-vidispine-addon/installation/sources/<subfolder>/` (max 20 subfolders, one ConfigMap each).
- **Image tag placeholder**: `<HULL-VIDISPINE-ADDON-VERSION>` in `hull-vidispine-addon.yaml` is replaced
  by the release pipeline. Never hard-code it.
- **Renovate-managed values**: `# renovate:` annotated tags and `ARG *_VERSION` are bumped by Renovate,
  `ARG *_CHECKSUM` by `update-checksum.sh`. Do not edit them by hand. Renovate ignores `**/files/test/**`,
  so the test chart's `hull-*.tgz`, `requirements.lock` and `requirements.txt` need manual updates.
- The image runs as non-root `noroot` (1001). `update-ca-certificates` needs root or a writable
  `/etc/ssl/certs` and must not fail the Job.

## Asking before running code

The repo grants Claude no permissions. Before the actions below, ask explicitly with the question dialog
(AskUserQuestion), naming the command and why. Do this even when the user asked for the action: a request
such as "run the tests" or "commit this" is not the permission. Only a yes to that question counts, never
for later sessions.

Ask before the first run in a session; the yes then covers that command for the session:

- code from the repo or written by Claude: `gauge run`, `.claude/skills/test/render.sh`, `pwsh`/`python`/`bash`
  scripts, `docker build`;
- downloaded code or local tool config: `npx`, `pip install`, `helm repo add/update`, `helm pull`;
- `helm template` (it can run post-renderer plugins and write files with `--output-dir`);
- the HULL plugin's MCP tools.

Ask every time, showing what goes out (message, branch, target):

- anything that changes git state or leaves the machine: commit, push, PR, comment, pipeline run, workflow
  dispatch, registry login.

Commands given in the skills are no exception. Read-only commands need no question: `git status/log/diff/show`,
`gh` and ADO reads, `helm lint`, `helm version`.

This rule is guidance, not a lock. To make Claude Code enforce it, work in "ask before acting" mode
instead of auto mode. To skip the prompts:

- for one session (CLI only): `claude --allowedTools "Bash(gauge run *)" "Bash(bash .claude/skills/test/render.sh *)"`
  allows the listed commands until that `claude` process ends;
- in VS Code: answer "Yes, and don't ask again" to a prompt. That stores the rule in your git-ignored
  `.claude/settings.local.json` until you remove it with `/permissions`.

## Skills

- `test`: render a case quickly with `helm template`, run Gauge, add a test, read a failed gated build.
- `release`: bump, merge, run pipeline 718, verify chart and image.
- `renovate`: change or debug the Renovate config, workflow, auto-approve and checksum hook.
