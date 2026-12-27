# End-to-end app flow

`blueprints/retail-store-sample-app.yaml` is a [Quali Torque](https://docs.qtorque.io)
blueprint that deploys the retail store sample into its own Kubernetes
namespace. `.github/workflows/end-to-end-app-flow.yaml` uses it to test pull
requests against a real running environment.

## Blueprint flow

Every microservice is a separate Helm release of its own chart in
`src/<service>/chart`, with the same stateful backends as
`src/app/helmfile.yaml`. Services with no dependencies deploy in parallel:

```text
prepare --+-- catalog (MySQL) ---------------------------+
          +-- carts (DynamoDB Local) --------------------+-- ui -- smoke
          +-- orders (PostgreSQL, RabbitMQ) --+----------+
                                              +-- checkout (Redis)
```

`checkout` waits for `orders`, and `ui` waits for all four services. Every
service has its own `<service>_tag` input; an empty value uses the chart's
release version. Because each service is its own grain, a Torque environment
update can change one service's tag and redeploy only that service.

## The end-to-end app flow

`.github/workflows/end-to-end-app-flow.yaml` (**End-to-end app flow** in the Actions tab) holds this app's
settings and calls the shared flow
[`demo-todo-items/.github/workflows/app-flow.yml`](https://github.com/knadendla/demo-todo-items/blob/main/.github/workflows/app-flow.yml),
which every app repo uses, so the stages and their scripts (`scripts/flow/` there) are maintained in one
place. Jobs show as `Flow / <stage>`. It runs the same
stages on every push to `demo-baseline-v1` and on every pull request from a new branch:

| Stage               | What happens                                                                           |
| ------------------- | -------------------------------------------------------------------------------------- |
| Plan                | which components changed since the base (all with `rebuild_all`)                       |
| Unit tests          | per changed component (`.github/scripts/unit-tests.sh`); a failure stops the flow      |
| Build and store     | image per changed component, pushed to GHCR                                            |
| CVE scan            | one job per component: `CVE scan (ui)`, …; Trivy report in `cve-<component>`           |
| Version the images  | `v<date>-<run>` on `demo-baseline-v1`, `rc-b<run>-<sha>` on pull requests              |
| Launch              | Torque starts the environment from this branch and hands its URL to Test               |
| Test                | verification suite against that URL, scored against `MIN_PASS_RATE` (90%)              |
| Report to Linear    | after Test, `demo-baseline-v1` only: one job per component, plus one for GitHub alerts |
| Promote and release | `demo-baseline-v1` only: images become `:baseline`, GitHub Release created             |
| Ready to merge      | pull requests only: comment with URL, versions and results; label; merge gate          |
| Flow summary        | always: one table on the run page with every stage and its result                      |

Every environment deploys the **latest version of each component**: the ones the branch changed at
this run's version, every other one at `:baseline`, which is the newest release that included it.
The shared `deploy-versions.sh` prints that list (run summary and PR comment).

**Until Torque is connected** (`TORQUE_SPACE` unset), Launch and Test are placeholders: Launch lists
the versions and prints the blueprint and inputs it would start, and Test records a simulated pass,
so the whole flow runs green end to end. Set the Torque settings below and the same jobs deploy and
test for real.

## Workflow

1. The shared `plan-builds.sh` compares the branch with its base and
   builds only the services listed in `.github/scripts/components.txt` whose sources
   changed, plus any service that has no baseline image yet.
2. Pushes to `demo-baseline-v1` also tag what they build as `baseline`. Pull
   requests deploy their own images for the services they changed and the
   baseline images for everything else.
3. The workflow starts the environment, smoke tests the UI and runs the
   Cypress e2e suite in `src/e2e`. The environment stays up until Torque ends it after
   `duration` minutes; set `KEEP_ENVIRONMENTS=false`, or untick `keep_environment` on a manual
   run, to end it right after the tests.
4. On a manual run, tick `compare_with_baseline` to also start a second
   environment that runs only baseline images. Both environments get the same
   tests, and the run summary lists each one's URL and result side by side.
5. Tests come from the shared suite in
   [`knadendla/demo-verification-suite/env-tests`](https://github.com/knadendla/demo-verification-suite/tree/main/env-tests):
   Playwright UI tests for the storefront and API tests per backend component,
   run for the components the branch changed. Manual runs can set
   `test_scope` (`changed` or `all`) and `test_types` (`both`, `ui` or `api`).
   A full-scope run also runs the repo's own e2e suite. Each environment's
   Playwright report is uploaded as an `env-tests-*` artifact.
6. Pull requests that meet the merge bar get the `ready-to-merge` label (rename it with
   `READY_TO_MERGE_LABEL`) and lose it when they stop meeting it.

## One-time setup

- In Torque, connect this repository to a space under
  **Automation > Repositories** with the name `retail-store-sample-app`, and
  make sure a Kubernetes agent is attached to the space.
- In GitHub, add these settings to the repository:

| Kind     | Name                    | Value                                                                   |
| -------- | ----------------------- | ----------------------------------------------------------------------- |
| Secret   | `TORQUE_TOKEN`          | Torque long-term API token                                              |
| Secret   | `LINEAR_API_KEY`        | Optional, Linear API key: security findings become Linear issues        |
| Secret   | `SECURITY_ALERTS_TOKEN` | Optional, token that reads Dependabot and secret scanning alerts        |
| Variable | `TORQUE_SPACE`          | Torque space name                                                       |
| Variable | `TORQUE_AGENT`          | Torque Kubernetes agent name                                            |
| Variable | `TORQUE_REPOSITORY`     | Optional, repository name in Torque if not the default                  |
| Variable | `TORQUE_HOSTNAME`       | Optional, Torque host if not `portal.qtorque.io`                        |
| Variable | `MIN_PASS_RATE`         | Optional, % of environment tests that must pass to merge (default `90`) |
| Variable | `KEEP_ENVIRONMENTS`     | Optional, `false` ends environments right after the tests               |
| Variable | `READY_TO_MERGE_LABEL`  | Optional, label for PRs that pass (default `ready-to-merge`)            |
| Variable | `ENV_TESTS_REF`         | Optional, branch or tag of the test suite (default `main`)              |

The cluster pulls images with the deploy job's own `GITHUB_TOKEN`, which is
limited to this repository's packages and expires when the job ends, so no
long-lived registry token is stored anywhere. If the GHCR packages are public,
the pull secret is not needed at all.

Images are built and pushed even without Torque; deploying, testing and
ending the environment are skipped while `TORQUE_SPACE` is unset. Run it once on
`demo-baseline-v1` (push or manual run) to publish the baseline images.

The cluster must be able to provision `LoadBalancer` services so the runner
can reach the store; the environment's `app_url` output holds the address.
