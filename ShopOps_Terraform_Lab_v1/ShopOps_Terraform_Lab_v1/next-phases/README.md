# Suites du projet (à ajouter après validation du socle)

Cette v1 ne provisionne pas encore les étapes suivantes. Elles seront ajoutées séparément, une fois l'EKS fonctionnel et les droits du Learner Lab confirmés.

## Étape 3 — Déploiement Retail Store

- Namespace `retail`.
- Déploiement des 5 services à partir des manifests upstream.
- Service `ui` de type `LoadBalancer`.
- Configuration du Cart sur DynamoDB `Items`.
- Pré-requis IAM à confirmer : les workloads doivent avoir les autorisations nécessaires pour lire/écrire dans `Items`. La v1 ne crée pas de rôle IRSA/policy.
- Vérifier la méthode d'exposition AWS Load Balancer compatible avec les permissions disponibles.

## Étape 4 — Jenkins

- EC2 `t3.small` et rôle/instance profile préexistant autorisé par le Lab.
- User-data : Java, Jenkins LTS, Docker, AWS CLI, kubectl et Trivy.
- Port 8080 restreint à l'IP de l'administrateur, jamais ouvert globalement.
- Webhook GitHub et pipeline Build → Trivy → Push ECR → `kubectl set image` → rollout.
- Le rôle Jenkins doit avoir les autorisations ECR push et EKS deploy nécessaires. Aucun rôle ne sera créé par défaut.

## Étape 5 — Prometheus & Grafana

- `kube-prometheus-stack` avec Helm dans `monitoring`.
- StorageClass gp3 et volumes EBS ; valider d'abord EBS CSI et ses permissions.
- Importer un dashboard puis vérifier une règle PrometheusRule.

## Étape 6 — CloudWatch & remédiation Serverless

- Ajouter seulement les logs/métriques utiles.
- Lambda/EventBridge et autorisations à confirmer avec le LabRole.

## Étape 7 — HPA & FinOps

- Metrics Server, ressources CPU/mémoire des Pods et HPA.
- Vérifier l'autoscaling puis supprimer les ressources dans l'ordre.
