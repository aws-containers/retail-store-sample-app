# ShopOps — Terraform Lab Pack (v1)

Cette archive est une base Terraform indépendante, préparée pour le projet ShopOps et l'environnement AWS Academy Learner Lab.

## Périmètre de cette version

Cette v1 automatise les éléments Terraform des étapes 1 et 2 qui peuvent être définis avec les informations actuellement disponibles :

- Bootstrap du state : bucket S3 privé, versioning, chiffrement et table DynamoDB de verrouillage.
- Budget AWS mensuel de 10 USD, **optionnel et désactivé par défaut**, car l'autorisation AWS Budgets n'a pas été vérifiée dans Learner Lab.
- VPC avec deux sous-réseaux publics dans deux AZ, Internet Gateway et aucune NAT Gateway.
- Cinq dépôts ECR : `retail-ui`, `retail-catalog`, `retail-cart`, `retail-orders`, `retail-checkout`.
- Cluster EKS et Managed Node Group de deux `t3.medium`.
- Add-ons EKS : VPC CNI, CoreDNS, kube-proxy et EBS CSI Driver.
- Table DynamoDB `Items` pour le service Cart, avec la clé de partition `id` et l'index global secondaire `idx_global_customerId` sur `customerId` (structure alignée sur le Terraform upstream).

Les phases Jenkins, Prometheus/Grafana, CloudWatch/Serverless et HPA ne sont pas provisionnées dans cette v1. Elles seront ajoutées après validation du socle EKS, pour éviter de multiplier les ressources payantes avant que le cluster fonctionne.

## Décisions importantes liées à Learner Lab

1. **Aucun rôle IAM ni aucune policy IAM n'est créé ou modifié par Terraform.** Les ARNs des rôles préexistants sont fournis en variables.
2. Le rôle du cluster (`cluster_role_arn`) et celui des nœuds (`node_role_arn`) sont deux entrées distinctes. Ne pas mettre `LabRole` dans les deux variables sans avoir confirmé que son trust policy autorise à la fois `eks.amazonaws.com` et `ec2.amazonaws.com`, et qu'il porte les policies EKS requises.
3. `ebs_csi_role_arn` est facultatif. S'il est vide, l'add-on EBS CSI utilisera les permissions du rôle des nœuds. Ce rôle doit alors déjà avoir la policy AWS EBS CSI appropriée. L'add-on peut être créé sans que le provisionnement des volumes fonctionne si les droits manquent.
4. La table `Items` est créée avec la clé `id` et le GSI `idx_global_customerId` sur `customerId`, conformément à la définition DynamoDB upstream. Cette v1 ne peut pas accorder au service Cart les droits DynamoDB : elle ne crée ni rôle IRSA, ni policy, ni attachement IAM. Le rôle effectif utilisé par les pods doit déjà posséder les droits DynamoDB sur la table et son index.
5. Les nœuds sont dans des subnets publics pour éviter une NAT Gateway payante. Les subnets attribuent une IPv4 publique aux instances. L'endpoint public Kubernetes est limité à la plage CIDR fournie dans `cluster_endpoint_public_access_cidrs`.
6. Le type `t3.medium` et Kubernetes `1.36` sont des valeurs initiales à vérifier dans la région et les quotas du Learner Lab avant tout `apply`.

## Prérequis

- Terraform CLI 1.17.3 (déjà installé sur le poste de travail) ou une version compatible >= 1.9.0.
- AWS CLI v2.
- Une session Learner Lab active et des identifiants temporaires configurés localement.
- Région `us-east-1` par défaut.
- Les ARNs exacts des rôles EKS préexistants et les permissions `iam:PassRole`, `eks:*` nécessaires.

Ne jamais copier des Access Keys, Secret Keys ou Session Tokens dans les fichiers `.tf`, `.tfvars`, GitHub ou la conversation.

## Ordre d'exécution recommandé

### A. Vérification préalable (lecture uniquement)

Depuis PowerShell, lancer le script de vérification :

```powershell
Set-ExecutionPolicy -Scope Process Bypass
.\scripts\preflight.ps1
```

Il vérifie l'identité AWS, les versions EKS disponibles et la présence de `t3.medium` dans des AZ de la région. Il tente également de lire les rôles IAM ; si Learner Lab refuse `iam:GetRole`, il affiche un avertissement. Ce script ne crée aucune ressource.

### B. Bootstrap du state

```powershell
Set-Location .\bootstrap
Copy-Item .\terraform.tfvars.example .\terraform.tfvars
notepad .\terraform.tfvars
terraform fmt -recursive
terraform init -backend=false
terraform validate
terraform plan
```

Renseigner un nom de bucket S3 mondialement unique dans `terraform.tfvars`. Laisser `create_budget = false` pour le premier test. Lire le plan. Le `plan` ne crée pas les ressources ; seul `apply` les crée.

Attention FinOps : le budget AWS envoie des notifications, mais ne bloque ni ne détruit les ressources. Un cluster EKS et deux nœuds `t3.medium`, puis les Load Balancers et volumes EBS des phases suivantes, peuvent dépasser 10 USD. Le budget de 10 USD n'est pas un plafond de dépense.

Après revue du plan :

```powershell
terraform apply
```

Cette étape crée le bucket et la table de verrouillage. Si AWS refuse `aws_budgets_budget` après activation ultérieure, garder le budget désactivé et demander au professeur/l'administrateur du lab comment les alertes Budgets sont gérées.

### C. Préparer le backend de l'infrastructure

```powershell
Set-Location ..\infra
Copy-Item .\backend.hcl.example .\backend.hcl
Copy-Item .\terraform.tfvars.example .\terraform.tfvars
notepad .\backend.hcl
notepad .\terraform.tfvars
```

Dans `backend.hcl`, remplacer le nom du bucket par celui créé à l'étape B. Le backend utilise le verrouillage natif S3 (`use_lockfile = true`) et conserve aussi la table DynamoDB du brief pour compatibilité. HashiCorp déprécie le verrouillage DynamoDB au profit du verrouillage S3 natif ; la présence des deux est une configuration de transition.

Dans `terraform.tfvars`, remplir obligatoirement :

- `cluster_role_arn` : ARN du rôle EKS Control Plane préexistant.
- `node_role_arn` : ARN du rôle EC2/EKS Node Group préexistant.
- `cluster_endpoint_public_access_cidrs` : IP publique du poste au format `/32`.

Pour obtenir l'IP publique depuis PowerShell :

```powershell
(Invoke-RestMethod -Uri "https://api.ipify.org").Trim() + "/32"
```

Ne pas remplacer cette restriction par `0.0.0.0/0`.

Initialiser et valider :

```powershell
terraform init -backend-config=backend.hcl
terraform fmt -recursive
terraform validate
terraform plan
```

Le `plan` nécessite une session AWS active et des rôles valides, mais ne crée pas les ressources. Examiner le plan et confirmer que les actions correspondent aux ressources prévues avant tout `apply`.

### D. Déploiement du socle

Seulement après validation des rôles, des quotas, des limites Learner Lab et du coût estimé :

```powershell
terraform apply
```

Après création, configurer kubectl avec la commande affichée dans les outputs, puis vérifier :

```powershell
aws eks update-kubeconfig --region us-east-1 --name shopops-eks
kubectl get nodes
kubectl get nodes -o wide
aws ecr describe-repositories --region us-east-1
aws dynamodb describe-table --table-name Items --region us-east-1
```

## Vérification des rôles

Les rôles doivent être préexistants et avoir les trusts et policies correspondants :

- Cluster role : trust principal `eks.amazonaws.com` et permissions EKS cluster service role.
- Node role : trust principal `ec2.amazonaws.com` et policies usuelles `AmazonEKSWorkerNodePolicy`, `AmazonEC2ContainerRegistryPullOnly` (ou `AmazonEC2ContainerRegistryReadOnly`) et `AmazonEKS_CNI_Policy` si le CNI est géré par le rôle des nœuds.
- EBS CSI role (si fourni) : rôle déjà configuré pour l'OIDC de ce cluster et policy `AmazonEBSCSIDriverPolicyV2`, `AmazonEBSCSIDriverEKSClusterScopedPolicy` ou `AmazonEBSCSIDriverPolicy` selon la configuration retenue.

Learner Lab peut refuser les commandes IAM de lecture. Dans ce cas, les détails doivent être vérifiés dans la console IAM ou auprès du professeur. Ne pas deviner un ARN à partir d'un nom tronqué.

## Nettoyage

Avant de détruire l'infrastructure : supprimer d'abord les ressources Kubernetes créées en aval (Services `LoadBalancer`, PVC/PV, monitoring, namespace `retail`, etc.). Ensuite, depuis `infra` :

```powershell
terraform plan -destroy
terraform destroy
```

Les objets de state dans S3 et les versions du bucket bootstrap ne sont pas supprimés automatiquement. Ne détruire le bucket de state qu'après avoir confirmé que l'état n'est plus nécessaire et après sauvegarde. Ne jamais lancer `terraform destroy` sur le mauvais dossier ou le mauvais workspace.

## Références techniques vérifiées le 9 décembre 2026

- Terraform AWS Provider 6.75.0 : https://registry.terraform.io/providers/hashicorp/aws/latest
- AWS EKS module n'est pas utilisé dans cette version : les ressources EKS sont déclarées directement, afin de mieux contrôler les paramètres et de ne pas dépendre de la création de rôles par un module.
- Versions EKS actuellement prises en charge : https://docs.aws.amazon.com/eks/latest/userguide/kubernetes-versions.html
- Add-on EBS CSI et permissions requises : https://docs.aws.amazon.com/eks/latest/userguide/ebs-csi.html
- Backend S3 / verrouillage : https://developer.hashicorp.com/terraform/language/backend/s3
- Retail Store Sample App et ses backends : https://github.com/aws-containers/retail-store-sample-app
