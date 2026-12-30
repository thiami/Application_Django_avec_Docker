# 🚀 Containerisation et automatisation CI/CD

## 📌 Présentation du projet

Ce dépôt s'inscrit dans une démarche DevOps dont l'objectif est de containeriser deux applications indépendantes, `front` et `api`, puis de mettre en place une chaîne d'intégration et de déploiement continus (CI/CD).

Les deux applications partagent une même base de données PostgreSQL, mais disposent chacune de leur propre code source et peuvent être construites et exécutées indépendamment.

L'objectif principal de ce projet est de mettre en pratique plusieurs outils et concepts DevOps :

- **Docker** : containerisation des applications.
- **GitHub Actions** : automatisation du pipeline CI/CD.
- **Helm** : gestion et validation des déploiements Kubernetes.
- **Kubernetes** : orchestration et déploiement des applications sur un cluster.

L'infrastructure Kubernetes est préparée dans un dépôt GitHub distinct. Ce dépôt-ci se concentre principalement sur la containerisation des applications et l'automatisation de leur cycle de livraison.

## 🧰 Technologies et outils utilisés

| Outil | Utilisation dans le projet |
|---|---|
| Docker | Création des images des applications afin de les containeriser. |
| Docker Buildx | Construction des images Docker dans le pipeline CI/CD. |
| Docker Hub | Stockage et publication des images Docker. |
| GitHub Actions | Automatisation des étapes d'intégration et de déploiement continus. |
| Helm | Validation du chart et déploiement de l'application sur Kubernetes. |
| Kubernetes | Orchestration et exécution des applications containerisées. |
| kubectl | Vérification de l'état du déploiement sur le cluster Kubernetes. |

## 🐳 Containerisation avec Docker

La containerisation permet de conditionner une application et ses dépendances dans une image Docker. Cette approche facilite son exécution dans différents environnements et rend son déploiement plus reproductible.

Le dépôt contient plusieurs Dockerfiles :

| Fichier | Description |
|---|---|
| `Dockerfile.front` | Définit la construction de l'image Docker de l'application `front`. |
| `Dockerfile.api` | Définit la construction de l'image Docker de l'application `api`. |
| `Dockerfile` | Dockerfile principal du projet. |
| `.dockerignore` | Définit les fichiers et répertoires à exclure du contexte de construction Docker. |

Les deux applications peuvent être construites indépendamment.

Exemple de construction de l'image frontend :

```bash
docker build -f Dockerfile.front -t ithiam/myfront_k8:latest .
```

Exemple de construction de l'image API :

```bash
docker build -f Dockerfile.api -t <nom-image-api>:latest .
```

Les images Docker peuvent ensuite être publiées sur un registre, comme Docker Hub, afin d'être utilisées lors du déploiement.

## ⚙️ Intégration continue et déploiement continu (CI/CD)

Le pipeline CI/CD est défini dans le fichier :

```text
.github/workflows/ci.yaml
```

Il est basé sur **GitHub Actions** et se déclenche lors d'un `push` ou d'une `pull_request` sur la branche `main`.

Le workflow est organisé en trois jobs : `test`, `build` et `deploy`.

### 1. Test et validation — CI

Le premier job, nommé `test`, est exécuté sur un environnement Ubuntu.

Il réalise les opérations suivantes :

- Récupération du code source avec `actions/checkout`.
- Installation de Helm.
- Vérification de la syntaxe et de la configuration du chart avec `helm lint`.
- Génération des manifests Kubernetes avec `helm template`.

Commandes utilisées :

```bash
helm lint ./ma_chart
helm template monapp ./ma_chart > /dev/null
```

Cette étape permet de détecter les erreurs de configuration du chart Helm avant de poursuivre le pipeline.

Elle est exécutée aussi bien lors d'un `push` que lors d'une `pull_request` sur `main`.

**À noter :** le workflow actuel réalise des vérifications Helm. Il ne contient pas encore de tests unitaires ou de tests d'intégration du code applicatif.

### 2. Construction et publication de l'image Docker — Build

Le job `build` dépend de la réussite du job `test`.

Il est exécuté uniquement lors d'un `push`.

Les étapes sont les suivantes :

1. Récupération du code source.
2. Configuration de Docker Buildx.
3. Connexion à Docker Hub.
4. Construction de l'image Docker du frontend.
5. Publication de l'image sur Docker Hub.

La construction utilise le fichier :

```text
Dockerfile.front
```

L'image publiée est :

```text
ithiam/myfront_k8
```

Deux tags sont générés :

- Le SHA du commit Git, pour identifier précisément la version construite.
- `latest`, pour désigner la dernière image publiée.

Cette stratégie permet de retrouver facilement l'image correspondant à un commit donné et de conserver une référence à la dernière version.

**Important :** dans le workflow actuel, seule l'image de `front` est construite et publiée. La construction et la publication de l'image `api` ne sont pas encore automatisées dans ce pipeline.

![alt text](image.png)

### 3. Déploiement continu — CD

Le job `deploy` dépend de la réussite du job `build`.

Il est exécuté uniquement lorsqu'un `push` est effectué sur la branche `main`.

Contrairement aux deux premiers jobs, il utilise un runner spécifique :

```text
k8s-runners
```

Ce runner permet d'exécuter les commandes nécessaires pour interagir avec le cluster Kubernetes.

Le pipeline réalise les opérations suivantes :

- Récupération du code source.
- Installation de Helm.
- Installation de kubectl.
- Déploiement ou mise à jour de l'application avec Helm.
- Vérification de l'état du déploiement avec kubectl.

La commande Helm utilisée est :

```bash
helm upgrade --install monapp ./ma_chart \
  --namespace default \
  --set front.image=${{ env.FRONT_IMAGE }}:${{ github.sha }} \
  --atomic \
  --timeout 5m
```

Cette commande permet de déployer l'application ou de mettre à jour un déploiement existant en utilisant l'image Docker correspondant au commit courant.

Les options `--atomic` et `--timeout 5m` permettent de rendre l'opération plus fiable : en cas d'échec du déploiement, Helm annule les modifications effectuées.

Enfin, le pipeline vérifie que le déploiement du frontend est correctement terminé :

```bash
kubectl rollout status deploy/front \
  -n default \
  --timeout=120s
```

Cette vérification permet de s'assurer que le déploiement Kubernetes du frontend a atteint son état attendu.

## 🔄 Vue globale du pipeline CI/CD

Le fonctionnement général du workflow peut être résumé ainsi :

```text
              PUSH / PULL REQUEST
                    sur main
                       |
                       v
              +------------------+
              |       TEST       |
              |                  |
              | Installation Helm|
              |    helm lint     |
              |  helm template   |
              +------------------+
                       |
                       v
                 Tests réussis ?
                       |
                       v
              +------------------+
              |      BUILD       |
              |                  |
              |  Docker Buildx   |
              | Construction de  |
              |  l'image front   |
              +------------------+
                       |
                       v
              +------------------+
              |      PUSH        |
              |                  |
              | Publication sur  |
              |    Docker Hub    |
              |                  |
              | Tag : commit SHA |
              | Tag : latest     |
              +------------------+
                       |
                       v
              +------------------+
              |      DEPLOY      |
              |                  |
              |   Helm upgrade   |
              |   Kubernetes     |
              +------------------+
                       |
                       v
              +------------------+
              |   VERIFICATION   |
              |                  |
              |  kubectl rollout |
              |      status      |
              +------------------+
```

Le job `build` est exécuté uniquement lors d'un `push`, après la validation Helm. Le job `deploy` est également réservé aux `push` sur `main`.

## ☸️ Kubernetes et Helm

Le déploiement des applications repose sur Kubernetes et Helm.

Le chart Helm utilisé dans ce projet se trouve dans :

```text
ma_chart/
```

Helm permet de gérer les ressources Kubernetes à partir de fichiers de configuration et de templates.

Dans ce dépôt, Helm intervient à deux niveaux :

- **CI :** validation du chart et génération des manifests Kubernetes.
- **CD :** installation ou mise à jour de l'application sur le cluster Kubernetes.

Le cluster Kubernetes et son infrastructure sont gérés dans un dépôt distinct.

Le runner `k8s-runners` utilisé par le workflow doit disposer de l'accès au cluster ainsi que des outils et permissions nécessaires au déploiement.

## 🔐 Configuration des secrets GitHub

Pour permettre au workflow de publier les images sur Docker Hub, deux secrets doivent être configurés dans les paramètres du dépôt GitHub :

| Secret | Description |
|---|---|
| `DOCKERHUB_USERNAME` | Nom d'utilisateur Docker Hub. |
| `DOCKERHUB_TOKEN` | Token d'accès Docker Hub. |

Ces secrets sont utilisés par l'étape de connexion à Docker Hub dans le workflow.


## 🎯 Objectifs DevOps du projet

Ce projet permet de mettre en pratique les principales étapes d'une chaîne DevOps :

- Containeriser des applications indépendantes avec Docker.
- Construire des images Docker reproductibles.
- Publier les images sur un registre Docker.
- Automatiser les vérifications de configuration avec GitHub Actions.
- Valider les charts Helm avant le déploiement.
- Automatiser le déploiement sur Kubernetes.
- Vérifier le bon déroulement des déploiements.

L'objectif est de réduire les interventions manuelles, de fiabiliser le processus de livraison et de faciliter le déploiement des applications à chaque nouvelle version.

![alt text](<Capture d’écran du 2026-12-29 23-15-38.png>)

## 👨‍💻 Auteur

**Thiami**