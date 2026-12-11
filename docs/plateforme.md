# Plateforme : cluster, Argo CD et Gateway

## Prérequis

- Docker (8 Go de RAM minimum), kind v0.33.0, kubectl, Helm v4, git
- Un jeton GitHub en lecture seule sur ce dépôt (permission Contents : Read-only)

## Du cluster vide à l'application déployée

**1. Créer le cluster** (1 control-plane + 3 workers)

~~~bash
kind create cluster --config cluster/kind-config.yaml
~~~

**2. Installer Argo CD** (seule installation manuelle)

~~~bash
helm repo add argo https://argoproj.github.io/argo-helm
helm upgrade --install argocd argo/argo-cd -n argocd --create-namespace \
  --version 10.20.0 -f argocd/install/values.yaml --wait
~~~

**3. Donner à Argo CD l'accès au dépôt privé** (le jeton n'est jamais commité)

~~~bash
kubectl create secret generic repo-kube -n argocd \
  --from-literal=type=git \
  --from-literal=url=https://github.com/LeonBecquet/kube.git \
  --from-literal=username=<utilisateur> --from-literal=password=<jeton>
kubectl label secret repo-kube -n argocd argocd.argoproj.io/secret-type=repository
~~~

**4. Tout déployer**

~~~bash
kubectl apply -f bootstrap/root-app.yaml
~~~

Argo CD déploie alors tout le contenu de `argocd/apps/`.

**5. Ouvrir les interfaces**

~~~bash
# Argo CD -> https://localhost:8080
kubectl -n argocd port-forward svc/argocd-server 8080:443

# Application via la Gateway -> http://localhost:8888
SVC=$(kubectl get svc -n envoy-gateway-system \
  -l gateway.envoyproxy.io/owning-gateway-name=fleetman-gateway \
  -o jsonpath='{.items[0].metadata.name}')
kubectl -n envoy-gateway-system port-forward svc/$SVC 8888:80
~~~

## Ordre de déploiement

| Vague | Application | Raison |
|---|---|---|
| -5 | envoy-gateway | Installe la Gateway API, utilisée ensuite |
| -4 | sealed-secrets | Doit tourner avant le secret MongoDB |
| -3 | fleetman-namespace | Le namespace doit exister avant l'appli |
| 0 / 1 | charts fleetman-* | Les composants (ceux qui en appellent d'autres en vague 1) |
| 5 | fleetman-gateway | La route a besoin de la web-app |

Chaque vague attend que la précédente soit saine (règle ajoutée dans `argocd/install/values.yaml`).

## Choix techniques

- **App of apps** : une Application par fichier dans `argocd/apps/`, lisible et simple à étendre.
- **Synchronisation automatique** : `prune` supprime ce qui disparaît du dépôt, `selfHeal` annule les modifications manuelles.
- **Envoy Gateway en ClusterIP** : aucun NodePort ni LoadBalancer, la Gateway est le seul point d'entrée.
- **Namespace créé par son manifeste**, pas par Argo CD, pour garder les labels Pod Security Standards.
- **Sealed Secrets dans kube-system** : outil de cluster, hors des restrictions de l'appli.
- **Versions figées partout** : nœuds kind, Argo CD, Envoy Gateway, Sealed Secrets.

## Modifier l'application

Changer `image.tag` dans `charts/<composant>/values.yaml`, commit, push. Argo CD déploie la nouvelle version en moins de 30 secondes, sans aucune commande.
## Clé privée de Sealed Secrets : sauvegarde et restauration

Le SealedSecret MongoDB ne peut être déchiffré que par la clé privée du contrôleur du cluster
de référence. Si le cluster est recréé, il faut restaurer cette clé, sinon le secret devient illisible.
La clé est sauvegardée **hors du dépôt** (poste de Leon + une copie hors ligne), jamais commitée.

Sauvegarde :

~~~bash
kubectl get secret -n kube-system -l sealedsecrets.bitnami.com/sealed-secrets-key -o yaml > sealed-secrets-key-backup.yaml
~~~

Restauration sur un nouveau cluster, après l'installation d'Argo CD et avant le `kubectl apply` de l'Application racine :

~~~bash
kubectl apply -f sealed-secrets-key-backup.yaml
# si le contrôleur tourne déjà, le redémarrer pour qu'il charge la clé restaurée
kubectl delete pod -n kube-system -l app.kubernetes.io/name=sealed-secrets
~~~
## Révoquer la clé Sealed Secrets (clé compromise)

La restauration ci-dessus sert quand on perd le cluster. Si la clé privée a fuité, il faut la révoquer.
Attention : tous les anciens SealedSecrets restent dans l'historique Git et sont déchiffrables avec la clé
qui a fuité. Changer la clé ne suffit donc pas, il faut aussi changer les valeurs des secrets.

1. Supprimer la clé compromise, le contrôleur en génère une nouvelle au redémarrage.
   Les Secrets déjà présents dans le cluster ne sont pas supprimés : l'application continue de tourner.

~~~bash
kubectl delete secret -n kube-system -l sealedsecrets.bitnami.com/sealed-secrets-key
kubectl rollout restart deployment sealed-secrets-controller -n kube-system
~~~

2. Récupérer le nouveau certificat public et le committer.

~~~bash
kubeseal --fetch-cert --controller-name sealed-secrets-controller --controller-namespace kube-system > manifests/secrets/sealed-secrets-cert.pem
~~~

3. Resceller avec de nouvelles valeurs, sans écrire le Secret en clair sur le disque.

~~~bash
kubectl create secret generic fleetman-mongodb-auth -n fleetman \
  --from-literal=username=fleetman --from-literal=password=<NOUVEAU_MOT_DE_PASSE> \
  --dry-run=client -o yaml \
  | kubeseal --cert manifests/secrets/sealed-secrets-cert.pem -o yaml > manifests/secrets/fleetman-mongodb-auth.yaml
~~~

   Même chose pour `fleetman-mongodb-keyfile`, avec un nouveau keyfile (`openssl rand -base64 756`).

4. Appliquer le nouveau mot de passe dans MongoDB : il ne lit le Secret qu'au premier démarrage.
   En production, `db.changeUserPassword()` avant de pousser le nouveau Secret. Dans notre maquette,
   suppression des PVC et réinitialisation par le Job PostSync. Pour un nouveau keyfile, les trois
   membres doivent redémarrer en même temps.

5. Commit et push : Argo CD applique les SealedSecrets, le contrôleur met à jour les Secrets.
   Redémarrer le tracker pour qu'il relise le mot de passe.

6. Sauvegarder la nouvelle clé hors du dépôt et détruire l'ancienne sauvegarde.

~~~bash
kubectl get secret -n kube-system -l sealedsecrets.bitnami.com/sealed-secrets-key -o yaml > sealed-secrets-key-backup.yaml
~~~

Hors incident, le contrôleur génère déjà une nouvelle clé tous les 30 jours et garde les anciennes
pour déchiffrer les secrets existants.