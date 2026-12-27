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

`.github/workflows/end-to-end-app-flow.yaml` (**End-to-end app flow** in the Actions tab) runs on
every push to `demo-baseline-v1` and every pull request. It holds only this app's settings and calls
the shared flow that every app repo uses,
[`demo-todo-items/.github/workflows/app-flow.yml`](https://github.com/knadendla/demo-todo-items/blob/main/.github/workflows/app-flow.yml).
**How the flow works** (stages, automatic merge or approval hold, CVE gate, Linear check, every
setting) **is in [`demo-todo-items/docs/app-flow.md`](https://github.com/knadendla/demo-todo-items/blob/main/docs/app-flow.md).**

In short: Plan → Unit tests → Build and store → CVE scan → Version → Launch → Test, then on
`demo-baseline-v1` Report to Linear and Promote and release, and on a pull request Ready to merge,
which merges it automatically when the tests met the bar or holds it for approval when they did not.
Jobs show as `Flow / <stage>`.

## What is specific to this app

| Where                                     | What                                                                                           |
| ----------------------------------------- | ---------------------------------------------------------------------------------------------- |
| `.github/scripts/components.txt`          | the five components: ui, cart, catalog, checkout, orders                                       |
| `.github/scripts/unit-tests.sh`           | unit tests per component: Java (Maven) for ui, cart and orders; catalog and checkout have none |
| `blueprints/retail-store-sample-app.yaml` | the Torque blueprint above; `blueprints/scripts/get-service-url.sh` finds the store URL        |
| `env_prefix: retail`                      | Torque environments are named `retail-<build>-<variant>`                                       |
| `image_template`                          | images are `ghcr.io/knadendla/retail-store-sample-app/retail-store-sample-<component>:<tag>`   |
| `extra_tests_command`                     | full-scope runs (`test_scope: all`) also run this repo's Cypress suite in `src/e2e`            |

Repository variables set today: `CVE_FAIL_SEVERITY=CRITICAL,HIGH` and `CVE_FAIL_MODE=new`, so a
build breaks when it brings a fixable critical or high CVE that the component's Linear issue does
not list yet. The `merge-approval` environment's reviewer approves held pull requests.

## One-time setup for Torque

- In Torque, connect this repository to a space under **Automation > Repositories** with the name
  `retail-store-sample-app`, and make sure a Kubernetes agent is attached to the space.
- In GitHub, set secret `TORQUE_TOKEN` and variables `TORQUE_SPACE` and `TORQUE_AGENT`. Until then
  Launch and Test are placeholders and pull requests wait for approval.

The cluster pulls images with the deploy job's own `GITHUB_TOKEN`, which is limited to this
repository's packages and expires when the job ends, so no long-lived registry token is stored. It
must be able to provision `LoadBalancer` services so the runner can reach the store; the
environment's `app_url` output holds the address.
