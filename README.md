# 4KUBE - Fleetman sur Kubernetes
 
Mini projet 4KUBE 2026-2027. On a déployé l'appli Fleetman sur un cluster kind, avec des charts Helm qui reposent sur un library chart, une Gateway API pour l'exposer, et Argo CD pour tout déployer depuis ce dépôt.
 
En dehors de l'installation de départ (voir plus bas), on ne fait aucun `kubectl apply` à la main : tout passe par un commit.
 
Dépôt distant : <https://github.com/LeonBecquet/kube>
 
## Le groupe
 
| Membre | Rôle |
|---|---|
| **Leon** | le cluster, Argo CD (app of apps, sync waves), Envoy Gateway, le contrôleur Sealed Secrets et les preuves GitOps |
| **Khalil** | le library chart `fleetman-lib`, les charts de la queue et du simulator, le test de panne, le README |
| **Leo** | les charts du tracker, de l'api-gateway, de la web-app et de MongoDB |
| **Jean-Baptiste** | le namespace et les Pod Security Standards, la sécurité des conteneurs, les SealedSecrets et les NetworkPolicies |
 
## Architecture
 
```
navigateur -> Envoy Gateway -> web-app -> api-gateway -> position-tracker -> MongoDB (3 membres)
                                                               ^
                        position-simulator -> queue (ActiveMQ) |
```
 
Le simulator envoie les positions des camions dans la queue ActiveMQ, le tracker les lit et les enregistre dans MongoDB, l'api-gateway interroge le tracker et la web-app affiche la carte. On utilise la release3 du tracker, celle qui stocke dans MongoDB.
 
Tout est dans le namespace `fleetman`. Tous les Services sont en ClusterIP, la seule entrée c'est la Gateway.
 
Les images `supinfo4kube` sont en 1.1.0. Le cluster qu'on utilise pour la démo tourne sur un PC x86, les fichiers `values-arm64.yaml` servent pour le Mac ARM de Leo.
 
## Organisation du dépôt
 
```
.
├── argocd/
│   ├── apps/                      # une Application par composant
│   └── install/values.yaml        # values du chart argo-cd
├── bootstrap/root-app.yaml        # l'Application racine (app of apps)
├── charts/
│   ├── fleetman-lib/              # le library chart
│   ├── fleetman-api-gateway/
│   ├── fleetman-mongodb/
│   ├── fleetman-position-simulator/
│   ├── fleetman-position-tracker/
│   ├── fleetman-queue/
│   └── fleetman-web-app/
├── cluster/kind-config.yaml       # 1 control-plane et 3 workers
├── docs/
│   ├── plateforme.md              # clé Sealed Secrets
│   ├── preuves/
│   └── references/                # docker-compose du sujet
├── manifests/
│   ├── gateway/                   # Gateway API
│   ├── namespace/                 # namespace avec les labels PSS
│   ├── network-policies/
│   └── secrets/                   # SealedSecrets et certificat public
└── README.md
```
 
## Les charts
 
Tout le code commun est dans le library chart `fleetman-lib`. Il ne déploie rien tout seul, il contient juste des modèles réutilisables :
 
```
charts/fleetman-lib/templates/
├── _deployment.tpl
├── _statefulset.tpl
├── _service.tpl
├── _pdb.tpl
├── _pvc.tpl
└── _helpers.tpl     # noms et labels
```
 
Chaque composant a son chart, qui déclare `fleetman-lib` comme dépendance dans son `Chart.yaml` et appelle ses modèles. Par exemple :
 
```
charts/fleetman-position-tracker/
├── Chart.yaml            # dépendance vers fleetman-lib
├── Chart.lock
├── values.yaml           # image, ports, probes, ressources, variables
├── values-arm64.yaml     # pour le Mac ARM de Leo
└── templates/
    ├── deployment.yaml
    ├── service.yaml
    └── pdb.yaml
```
 
Du coup un chart de composant contient surtout des values. Si on corrige quelque chose dans la library, ça s'applique à tous les composants.
 
## Prérequis
 
- Docker (on conseille au moins 6 Go de RAM pour Docker)
- kind 0.33
- kubectl
- Helm 4
- `kubeseal`, seulement si on veut sceller un nouveau secret
 
## Déploiement de l'application
 
### 1. Décompresser le zip
 
Le zip contient le dépôt (dossier `kube`, avec son historique Git) et la clé privée de Sealed Secrets, à la racine du dossier `kube` :
 
```bash
unzip Fleetman-4KUBE.zip
cd kube
```
 
Argo CD ne lit pas les fichiers du zip mais le dépôt GitHub d'origine (<https://github.com/LeonBecquet/kube>). Il faut donc avoir accès à ce dépôt (étape 5).
 
### 2. Créer le cluster
 
```bash
kind create cluster --name fleetman --config cluster/kind-config.yaml
```
 
### 3. Restaurer la clé privée de Sealed Secrets
 
Elle est fournie dans le zip, à la racine du dossier `kube`, mais elle n'est pas dans le dépôt Git : le `.gitignore` l'exclut. Il faut la restaurer **avant** que le contrôleur démarre, sinon il crée une nouvelle clé et n'arrive plus à déchiffrer nos secrets :
 
```bash
kubectl apply -f sealed-secrets-key-backup.yaml
```
 
### 4. Installer Argo CD
 
```bash
helm repo add argo https://argoproj.github.io/argo-helm
helm install argocd argo/argo-cd --version 10.20.0 -n argocd --create-namespace -f argocd/install/values.yaml
```
 
### 5. Donner accès au dépôt à Argo CD
 
Le dépôt est privé, donc Argo CD a besoin d'un token GitHub d'un compte qui a accès au dépôt.
 
Pour créer ce token sur GitHub :
 
1. *Settings > Developer settings > Personal access tokens > Tokens (classic) > Generate new token (classic)*.
2. Donner un nom (par exemple `argocd-fleetman`) et une expiration courte.
3. Cocher le scope `repo`, puis *Generate token* et copier le token (il ne s'affiche qu'une fois).
 
 
On met ensuite le token dans un Secret qui n'est pas commité, avec son nom d'utilisateur GitHub :
 
```bash
kubectl create secret generic repo-kube -n argocd \
  --from-literal=type=git \
  --from-literal=url=https://github.com/LeonBecquet/kube \
  --from-literal=username=<utilisateur> \
  --from-literal=password=<token>
kubectl label secret repo-kube -n argocd argocd.argoproj.io/secret-type=repository
```
 
### 6. Lancer l'app of apps
 
Argo CD déploie le reste tout seul en quelques minutes :
 
```bash
kubectl apply -f bootstrap/root-app.yaml
```
 
### 7. Accéder à Argo CD et à l'appli
 
- Argo CD : <https://localhost:8080>
- Fleetman : <http://localhost:8888>
 
```bash
kubectl port-forward svc/argocd-server -n argocd 8080:443
 
SVC=$(kubectl get svc -n envoy-gateway-system -l gateway.envoyproxy.io/owning-gateway-name=fleetman-gateway -o jsonpath='{.items[0].metadata.name}')
kubectl port-forward -n envoy-gateway-system svc/$SVC 8888:80
```
 
> **Note :** pensez à changer le mot de passe admin d'Argo CD après la première connexion et à supprimer `argocd-initial-admin-secret`.
 
## Modifier l'application
 
On ne touche jamais au cluster directement, tout passe par Git. Par exemple pour changer la version d'une image :
 
1. On modifie le tag de l'image dans le `values.yaml` du chart, par exemple `charts/fleetman-web-app/values.yaml`.
2. On vérifie le chart avec `helm lint charts/fleetman-web-app`.
3. On commit et on push :
 
```bash
git add charts/fleetman-web-app/values.yaml
git commit -m "feat(web-app): passer l'image en version X"
git push
```
 
Argo CD voit le commit en moins de 30 secondes, passe l'Application en `OutOfSync` puis la synchronise. Kubernetes remplace les pods un par un (rolling update), donc l'appli reste disponible. On peut suivre ça dans l'interface d'Argo CD ou avec :
 
```bash
kubectl rollout status deployment/fleetman-web-app -n fleetman
```
 
Pour revenir en arrière, on fait `git revert` du commit et on push, Argo CD remet l'ancienne version.
 
C'est comme ça qu'on a corrigé la queue, voir [gitops-commit.md](docs/preuves/gitops-commit.md). Et si quelqu'un modifie un objet à la main avec kubectl, Argo CD l'annule (voir [gitops-selfheal.md](docs/preuves/gitops-selfheal.md)).
 
## Choix techniques
 
### Argo CD
 
L'Application `root` lit le dossier `argocd/apps/` et crée les 13 Applications. Elles sont toutes en sync automatique avec `prune` et `selfHeal` : si on supprime un fichier dans Git il disparaît du cluster, et si quelqu'un modifie un objet à la main Argo CD le remet comme dans Git. Argo CD relit le dépôt toutes les 30 secondes.
 
Pour l'ordre de déploiement on utilise des sync waves. Par défaut Argo CD considère qu'une Application fille est prête dès qu'elle est créée, donc on a ajouté un health check en Lua dans les values d'Argo CD pour qu'une wave attende vraiment que la précédente soit `Healthy`.
 
| Wave | Ce qui est déployé |
|---:|---|
| -5 | envoy-gateway (CRDs de la Gateway API) |
| -4 | sealed-secrets (le contrôleur) |
| -3 | le namespace, pour que les labels PSS soient là avant le premier pod |
| -2 | les SealedSecrets de MongoDB |
| -1 | MongoDB |
| 0 | queue, api-gateway |
| 1 | web-app, position-simulator, position-tracker |
| 5 | la Gateway et la HTTPRoute |
| 6 | les NetworkPolicies, en dernier |
 
Au début la Gateway était déployée avant la web-app. Sa HTTPRoute ne trouvait pas son Service, passait en `Degraded`, et du coup tout le déploiement restait bloqué. On l'a passée en wave 5.
 
### Helm
 
On a choisi un library chart pour ne pas recopier six fois les mêmes templates. Les réglages communs (securityContext, PodDisruptionBudget, répartition sur les nœuds, tolérances) sont écrits une seule fois.
 
Les 7 charts passent `helm lint`, voir [helm-lint.md](docs/preuves/helm-lint.md).
 
On ne fait jamais `helm install` pour l'appli : Argo CD génère les manifests avec Helm et les applique lui-même. C'est pour ça que `helm list` ne montre rien. Pour revenir en arrière on fait un revert dans Git.
 
### Gateway API
 
On utilise Envoy Gateway 1.10. La Gateway `fleetman-gateway` écoute en HTTP sur le port 80 et la HTTPRoute envoie tout vers le Service de la web-app. On a ajouté une ressource `EnvoyProxy` pour que le Service d'Envoy soit en ClusterIP : kind n'a pas de load balancer et on ne voulait pas ouvrir de NodePort, donc on passe par un port-forward.
 
### Sécurité
 
Le namespace `fleetman` est en Pod Security `restricted` (enforce, audit et warn). Tous les conteneurs tournent :
 
- en non-root ;
- avec le système de fichiers en lecture seule ;
- sans élévation de privilèges ;
- sans capabilities ;
- avec le profil seccomp par défaut.
 
Quand une image a besoin d'écrire quelque part, on monte un `emptyDir` à cet endroit plutôt que de baisser la sécurité.
 
Les identifiants MongoDB et le keyFile du replica set sont dans Git sous forme de SealedSecrets. Pour sauvegarder, restaurer ou révoquer la clé, tout est dans [docs/plateforme.md](docs/plateforme.md).
 
Pour le réseau on part d'un default-deny sur tout le namespace, on autorise le DNS, puis on ouvre seulement les flux dont l'appli a besoin. La console ActiveMQ (port 8161) reste fermée.
 
Plus de détails dans [securite.md](docs/preuves/securite.md) et [networkpolicies-tests.md](docs/preuves/networkpolicies-tests.md).
 
### MongoDB en replica set
 
Le tracker enregistre les positions dans MongoDB mais il les relit aussi pour répondre à la web-app : si la base tombe, la carte se vide. Avec une seule instance sur un volume `local-path`, le volume reste collé à son nœud, donc si ce nœud tombe le pod MongoDB ne peut pas redémarrer ailleurs.
 
On a donc fait un replica set de 3 membres dans un StatefulSet, un par worker :
 
- chaque membre a son PVC, et c'est MongoDB qui réplique les données entre les 3 ;
- un Service headless donne un nom DNS fixe à chaque membre ;
- les membres s'authentifient entre eux avec un keyFile (SealedSecret) ;
- un Job lancé par Argo CD après la synchro (hook `PostSync`) initialise le replica set `rs0` ;
- le tracker se connecte avec l'URI du replica set et trouve tout seul le primaire.
 
## Résistance à la perte d'un nœud worker
 
Le cluster a 3 workers et on a fait en sorte que l'appli continue de marcher si l'un d'eux tombe :
 
- les composants ont 2 réplicas (api-gateway, web-app, tracker) et des `topologySpreadConstraints` les placent sur des nœuds différents ;
- les tolérances `not-ready` et `unreachable` sont à 30 secondes au lieu de 5 minutes par défaut, donc les pods d'un nœud perdu sont recréés ailleurs beaucoup plus vite ;
- des PodDisruptionBudgets empêchent un `kubectl drain` d'arrêter tous les réplicas d'un composant en même temps.
 
Ce qui se passe quand un worker tombe :
 
| Composant | Comportement |
|---|---|
| **api-gateway, web-app, tracker** | le réplica restant continue de répondre pendant que Kubernetes recrée l'autre sur un nœud sain. |
| **simulator et queue** | ils n'ont qu'un réplica, ils sont recréés sur un autre nœud au bout de 30 secondes. Les messages qui étaient dans la queue à ce moment-là sont perdus, mais ce sont des positions GPS qui sont renvoyées en continu, donc on perd juste quelques positions. |
| **MongoDB** | il reste 2 membres sur 3, la majorité est gardée. Si le membre perdu était le primaire, les deux autres en élisent un nouveau en une dizaine de secondes et le tracker bascule dessus sans redémarrer. Le membre perdu reste en `Pending` (son volume est sur le nœud arrêté) et revient tout seul quand le nœud redémarre, en rattrapant ce qu'il a raté. |
 
> **Limite :** si deux workers tombent en même temps, il ne reste qu'un membre MongoDB sur 3, il n'y a plus de majorité et la base ne peut plus écrire. On tient donc la perte d'un seul worker à la fois.
 
Le test est dans [failover.md](docs/preuves/failover.md).
 
## Les preuves
 
Tout est dans [`docs/preuves/`](docs/preuves/) :
 
| Fichier | Contenu |
|---|---|
| [etat-cluster.md](docs/preuves/etat-cluster.md) | nœuds, pods, Applications et images |
| [argo_13.png](docs/preuves/argo_13.png) | les 13 Applications Synced et Healthy |
| [web_kube.png](docs/preuves/web_kube.png) | l'appli qui marche à travers la Gateway |
| [gitops-commit.md](docs/preuves/gitops-commit.md) | une correction déployée juste avec un commit |
| [gitops-selfheal.md](docs/preuves/gitops-selfheal.md) | un `kubectl scale` annulé par Argo CD |
| [helm-lint.md](docs/preuves/helm-lint.md) | les 7 charts validés |
| [securite.md](docs/preuves/securite.md) | PSS, conteneurs, Sealed Secrets |
| [networkpolicies-tests.md](docs/preuves/networkpolicies-tests.md) | 5 tests, tous conformes |
| [mongodb-tracker-replicaset.png](docs/preuves/mongodb-tracker-replicaset.png) | le tracker connecté au replica set |
| [failover.md](docs/preuves/failover.md) | le test de panne d'un worker |
 
