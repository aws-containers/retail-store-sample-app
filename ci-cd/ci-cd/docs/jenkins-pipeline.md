# ShopOps – Jenkins CI/CD Pipeline

## 1. Présentation

Le pipeline Jenkins automatise la construction, l'analyse de sécurité et le déploiement du microservice UI de ShopOps.

Le pipeline est défini dans le fichier `Jenkinsfile`, situé à la racine du dépôt.

## 2. Architecture du pipeline

```text
GitHub
   |
   v
Jenkins
   |
   v
Checkout
   |
   v
Build Docker Image
   |
   v
Security Scan - Trivy
   |
   v
Push to Amazon ECR
   |
   v
Deploy to Amazon EKS
```

## 3. Description des étapes

### Étape 1 : Checkout

Jenkins récupère le code source depuis le dépôt GitHub.

### Étape 2 : Build Docker Image

Jenkins construit l'image Docker du microservice UI à partir du dossier `src/ui`.

### Étape 3 : Security Scan - Trivy

Trivy analyse l'image Docker afin de détecter les vulnérabilités de niveau HIGH et CRITICAL.

Le pipeline échoue si ces vulnérabilités sont détectées.

### Étape 4 : Push to Amazon ECR

Après la vérification de sécurité, Jenkins se connecte à Amazon ECR et publie l'image Docker.

### Étape 5 : Deploy to Amazon EKS

Jenkins met à jour l'image utilisée par le Deployment Kubernetes et vérifie le résultat du déploiement.

## 4. Services AWS utilisés

- Amazon EC2 : hébergement de Jenkins.
- IAM LabRole : autorisation d'accès aux services AWS.
- Amazon ECR : stockage des images Docker.
- Amazon EKS : orchestration des conteneurs.

## 5. État de réalisation

Le fichier `Jenkinsfile` a été créé.

Les étapes du pipeline sont définies, mais leur exécution complète doit encore être testée avec les ressources ECR et EKS et les noms Kubernetes définitifs.

## 6. Vérification finale

Un pipeline réussi doit afficher le statut SUCCESS dans Jenkins et confirmer le déploiement du microservice UI dans le namespace `retail`.
