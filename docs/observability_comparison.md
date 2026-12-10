# CloudWatch vs Prometheus in ShopOps

| Topic | CloudWatch | Prometheus + Grafana |
| --- | --- | --- |
| Sees | EC2 node metrics from outside (CPU, network, status checks). No pods; node memory needs an extra agent. | Nodes, pods, containers and Kubernetes state (restarts, CrashLoopBackOff, memory). |
| Granularity | 5 minutes (basic monitoring) | Seconds (chart default scrape interval is about 30 s) |
| History | Kept by AWS, survives `make down` | 3 days at most in our values; deleted with the volumes at `make down` |
| Cost | EC2 basic metrics are free; one alarm, SNS and Lambda cost cents | Free software, but requests about 0.6 vCPU and 1.1 GiB on our 2 nodes, plus 15 GiB of gp3 |
| Alerting path | Alarm -> SNS -> Lambda -> DynamoDB + S3 | PrometheusRule -> Alertmanager (we configured no external receiver) |
| Our alert | Average node CPU > 75% over 5 minutes | Container in CrashLoopBackOff for 1 minute |
| Setup effort | A few Terraform resources and a small Lambda | Helm chart, values file, EBS CSI driver, StorageClass |
| If the cluster is unhealthy | Keeps watching the nodes | Can fail together with the cluster |

## When to use which

- **CloudWatch:** infrastructure alarms that must work even if Kubernetes does not, and that should trigger AWS actions.
- **Prometheus:** finding out what is wrong inside the cluster: which pod, which container, and since when.

They complement each other: CloudWatch can say the nodes are busy, and Grafana shows which pods are using the CPU.

**Limit of our alarm:** it averages the Auto Scaling group, so one saturated node can be hidden by an idle one.

## Evidence

![CloudWatch alarm graph](img/s6/cloudwatch_alarm.png)

![Grafana node CPU](img/s6/grafana_cpu.png)
