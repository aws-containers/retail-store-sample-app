# Jenkins Server Setup – ShopOps

## 1. Création de l'instance EC2

Une instance Amazon EC2 a été créée pour héberger le serveur Jenkins.

| Paramètre | Valeur |
|---|---|
| Instance name | shopops-jenkins |
| Instance type | t3.small |
| Operating system | Ubuntu Server |
| AWS Region | us-east-1 |
| IAM Role | LabRole |

## 2. Installation de Java

Jenkins utilise Java pour fonctionner.

Version installée : OpenJDK 21.

Vérification :

```bash
java -version
```

## 3. Installation de Jenkins

Jenkins a été installé sur le serveur EC2 et configuré comme service Linux.

Vérification :

```bash
sudo systemctl status jenkins
```

Le service Jenkins est actif.

L'interface web est accessible sur le port 8080.

## 4. Installation de Docker

Docker Engine a été installé et démarré.

Vérification :

```bash
docker --version
sudo systemctl status docker
```

L'utilisateur Jenkins a également été autorisé à utiliser Docker.

Test :

```bash
sudo -u jenkins docker ps
```

## 5. Installation des outils complémentaires

Les outils suivants ont été installés :

- Git : gestion du code source.
- Trivy : analyse de sécurité des images Docker.
- AWS CLI : interaction avec les services AWS.

Commandes de vérification :

```bash
git --version
trivy --version
aws --version
```

## 6. Configuration IAM

L'instance EC2 utilise le rôle IAM `LabRole` pour accéder aux services AWS.

Vérification :

```bash
aws sts get-caller-identity
```

Aucune clé AWS statique n'est nécessaire dans le dépôt GitHub.

## 7. Sécurité

- L'accès SSH est limité à l'adresse IP autorisée dans le groupe de sécurité.
- L'interface Jenkins utilise le port 8080.
- La clé privée SSH reste sur la machine du propriétaire.
- Les mots de passe et les identifiants ne sont pas publiés sur GitHub.

## 8. État du travail

Jenkins, Java, Docker, Git, Trivy et AWS CLI sont installés.

La configuration du pipeline CI/CD et son exécution restent à finaliser et à tester.
<img width="1790" height="922" alt="Capture d&#39;écran 2026-12-01 210006" src="https://github.com/user-attachments/assets/50e2b016-d768-49c8-ba77-41e3f8e87d4a" />
<img width="1915" height="1056" alt="Capture d&#39;écran 2026-12-01 205910" src="https://github.com/user-attachments/assets/4625e199-a1d1-48d1-a84c-a243a9431559" />
<img width="1917" height="1021" alt="Capture d&#39;écran 2026-12-01 205803" src="https://github.com/user-attachments/assets/e8b87979-58ba-43f8-816b-41bc1ad3fb9f" />
