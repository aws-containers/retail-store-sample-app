# ShopOps – Jenkins CI/CD

## 1. Présentation

Cette partie du projet ShopOps consiste à mettre en place un serveur Jenkins sur AWS EC2 afin d'automatiser le processus CI/CD de l'application e-commerce.

**Objectifs :**
- Installer et configurer Jenkins.
- Préparer l'environnement Docker.
- Analyser les images Docker avec Trivy.
- Utiliser AWS CLI pour accéder aux services AWS.
- Préparer l'intégration avec GitHub.
- Automatiser le déploiement vers Amazon EKS.

## 2. Environnement utilisé

| Élément | Configuration |
|---|---|
| Cloud | AWS Academy Learner Lab |
| Région | us-east-1 |
| Instance EC2 | shopops-jenkins |
| Type | t3.small |
| Système | Ubuntu Server |
| Java | OpenJDK 21 |
| Jenkins | Installé et démarré |
| Docker | Installé et démarré |
| Git | Installé |
| Trivy | Installé |
| AWS CLI | Installé |
| Rôle IAM | LabRole |

## 3. Travail réalisé

Les opérations suivantes ont été réalisées sur le serveur EC2 :

- Création de l'instance EC2 dédiée à Jenkins.
- Installation de Java.
- Installation et démarrage du service Jenkins.
- Configuration initiale de Jenkins et création du compte administrateur.
- Installation de Docker.
- Configuration de l'accès Docker pour l'utilisateur Jenkins.
- Installation de Git.
- Installation de Trivy pour l'analyse de sécurité des images.
- Installation d'AWS CLI.
- Vérification de l'identité AWS avec le rôle IAM LabRole.

## 4. Vérifications

Commandes utilisées :

```bash
java -version
jenkins --version
docker --version
git --version
trivy --version
aws --version
aws sts get-caller-identity
sudo systemctl status jenkins
sudo systemctl status docker
sudo -u jenkins docker ps
```

## 5. Étapes restantes

- Installer kubectl.
- Configurer l'accès au cluster Amazon EKS.
- Créer le Jenkinsfile.
- Configurer la connexion entre GitHub et Jenkins.
- Configurer le webhook GitHub.
- Préparer les étapes Build, Scan, Push et Deploy.
- Exécuter et vérifier le pipeline CI/CD.

## 6. Sécurité

Le serveur EC2 utilise le rôle IAM LabRole.

Les mots de passe, clés privées SSH, clés AWS et autres informations confidentielles ne doivent jamais être publiés dans le dépôt GitHub.

Le fichier `shopops-key.pem` reste uniquement sur la machine de son propriétaire.

## 7. Captures d'écran

Les captures d'écran des installations, configurations et tests seront ajoutées dans le dossier `screenshots/` afin de présenter les preuves du travail réalisé.

---

**Projet :** ShopOps – Déploiement automatisé d'une plateforme e-commerce sur Amazon EKS.

**Composant :** Jenkins / CI-CD.
