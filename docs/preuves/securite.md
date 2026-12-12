# Preuves : sécurité et réseau

## 1. Le namespace `fleetman` applique le profil PSS `restricted`

**Objectif :** montrer que le namespace porte les labels Pod Security Standards
`enforce`, `audit` et `warn` en `restricted`, version alignée sur le cluster (v1.37).

```console
$ kubectl config current-context
kind-fleetman
```

```
$ kubectl get nodes
NAME                   STATUS   ROLES           AGE   VERSION
fleetman-control-plane Ready    control-plane   14m   v1.37.0
fleetman-worker        Ready    <none>          14m   v1.37.0
fleetman-worker2       Ready    <none>          14m   v1.37.0
fleetman-worker3       Ready    <none>          14m   v1.37.0
```

```
$ kubectl apply -f manifests/namespace/fleetman.yaml
namespace/fleetman created
```
```
$ kubectl get ns fleetman --show-labels
NAME       STATUS   AGE   LABELS
fleetman   Active   10s   kubernetes.io/metadata.name=fleetman,
pod-security.kubernetes.io/audit-version=v1.37,
pod-security.kubernetes.io/audit=restricted,
pod-security.kubernetes.io/enforce-version=v1.37,
pod-security.kubernetes.io/enforce=restricted,
pod-security.kubernetes.io/warn-version=v1.37,
pod-security.kubernetes.io/warn=restricted
```

**Constat :** les trois modes (`enforce`, `audit`, `warn`) sont en `restricted`,
avec la version `v1.37` comme les nœuds du cluster.


## 2. Un pod non conforme est refusé à l'admission


**Objectif :** montrer que `enforce: restricted` bloque un pod sans securityContext.

```console
$ kubectl run test-pss --image=supinfo4kube/queue:1.1.0 -n fleetman --dry-run=server
Error from server (Forbidden): pods "test-pss" is forbidden: violates PodSecurity "restricted:v1.37": allowPrivilegeEscalation != false (container "test-pss" must set securityContext.allowPrivilegeEscalation=false), unrestricted capabilities (container "test-pss" must set securityContext.capabilities.drop=["ALL"]), runAsNonRoot != true (pod or container "test-pss" must set securityContext.runAsNonRoot=true), seccompProfile (pod or container "test-pss" must set securityContext.seccompProfile.type to "RuntimeDefault" or "Localhost")
```

**Constat :** l'admission refuse le pod et liste les champs manquants :
`allowPrivilegeEscalation`, `capabilities.drop`, `runAsNonRoot`, `seccompProfile`.


## 3. Les images tournent en non-root avec rootfs en lecture seule


**Objectif :** identifier les dossiers écrits par chaque image, puis vérifier que
l'application complète fonctionne avec les contraintes prévues pour K8s.

**Méthode :**
1. `docker diff` sur la stack de référence (`docs/references/docker-compose.yaml`)
   pour lister les écritures de chaque conteneur.
2. Contre-épreuve sur une stack durcie : `read_only`, `user: 10001:10001`,
   `cap_drop: ALL`, `no-new-privileges`, et un tmpfs sur chaque dossier identifié.

**Cartographie :**

| Image | Dossiers en écriture | Volume K8s |
|---|---|---|
| api-gateway, position-tracker | `/tmp` | `emptyDir` |
| position-simulator | `/tmp` | `emptyDir` | 
| queue | `/tmp`, `/apache-activemq-5.17.3/tmp`, `/apache-activemq-5.17.3/data` | `emptyDir` ×3 | `data/` 
| web-app | `/var/cache/nginx`, `/run` | `emptyDir` ×2 | 
| mongodb | `/tmp`, `/data/db`, `/data/configdb` | `emptyDir` + PVC | 


Sorties brutes de <code>docker diff</code> (stack de référence)

```console
$ docker diff references-fleetman-api-gateway-1

C /tmp
A /tmp/hsperfdata_root
A /tmp/hsperfdata_root/1
A /tmp/tomcat-docbase.8080.9093821228007945330
A /tmp/tomcat.8080.10590268818754925800
A /tmp/tomcat.8080.10590268818754925800/work
A /tmp/tomcat.8080.10590268818754925800/work/Tomcat
A /tmp/tomcat.8080.10590268818754925800/work/Tomcat/localhost
A /tmp/tomcat.8080.10590268818754925800/work/Tomcat/localhost/ROOT
```

**Contre-épreuve (stack durcie, application fonctionnelle sur http://localhost:30080) :**

```console
$ docker diff git-fleetman-api-gateway-1
>
```
Sortie vide = reussite du test, aucun fichier n'est modifié dans l'image

```
$ docker exec git-fleetman-api-gateway-1 id
uid=10001 gid=10001 groups=10001
```

Même vérification (diff vide + UID 10001) faite sur les 6 conteneurs ;
  seul l'extrait de l'api-gateway est reproduit ici.
  
**Constat :**
- Les 6 conteneurs tournent en UID/GID 10001, la valeur par défaut de `fleetman-lib`.
- Le rootfs n'est jamais modifié. Seule exception apparente, la queue :
  `/apache-activemq-5.17.3/tmp` n'existe pas dans l'image, et Docker a créé ce point
  de montage avant le démarrage. Ce n'est pas une écriture de l'application.
- MongoDB 3.6 accepte un UID arbitraire (10001), à revalider avec la version retenue.
- Différences avec K8s : les tmpfs ont dû être montés en `mode=1777`, alors qu'un
  `emptyDir` est inscriptible par tous par défaut. Un PVC, en revanche, nécessite `fsGroup`.


## 4. Le Secret MongoDB est chiffré avec Sealed Secrets

**Objectif :** montrer que les identifiants MongoDB sont dans le dépôt uniquement sous
forme chiffrée, que le cluster sait les déchiffrer, et qu'aucun secret en clair n'a
jamais été commité.

**Méthode :**
1. Le contrôleur Sealed Secrets (chart 2.22.0, namespace `kube-system`) est déployé par
   Argo CD en vague -4, avant le namespace (-3) et les SealedSecrets (-2).
2. Le Secret est chiffré avec le certificat public du contrôleur
   (`manifests/secrets/sealed-secrets-cert.pem`). Le Secret en clair n'est jamais écrit
   sur le disque : il est généré avec `--dry-run=client` et envoyé directement à `kubeseal`.

   ```bash
   kubectl create secret generic fleetman-mongodb-auth -n fleetman \
     --from-literal=username=fleetman --from-literal=password=<MOT_DE_PASSE> \
     --dry-run=client -o yaml \
     | kubeseal --cert manifests/secrets/sealed-secrets-cert.pem -o yaml > manifests/secrets/fleetman-mongodb-auth.yaml
   ```

3. La portée est `strict` (par défaut) : le SealedSecret ne se déchiffre que sous ce nom
   et dans le namespace `fleetman`.
4. La clé privée du contrôleur est sauvegardée hors du dépôt (`sealed-secrets-key-backup.yaml`,
   ignoré par `.gitignore`) pour pouvoir recréer le cluster. La procédure est dans
   [docs/plateforme.md](../plateforme.md).

### Le contrôleur déchiffre les SealedSecrets

Sorties relevées sur un cluster recréé de zéro, après restauration de la clé et
synchronisation par Argo CD :

```console
$ kubectl get pods -n kube-system -l app.kubernetes.io/name=sealed-secrets
NAME                                        READY   STATUS    RESTARTS   AGE
sealed-secrets-controller-7b58c5948-67slp   1/1     Running   0          5m17s

$ kubectl get sealedsecret -n fleetman
NAME                       STATUS   SYNCED   AGE
fleetman-mongodb-auth               True     5m10s
fleetman-mongodb-keyfile            True     5m10s

$ kubectl get secret -n fleetman
NAME                       TYPE     DATA   AGE
fleetman-mongodb-auth      Opaque   2      5m10s
fleetman-mongodb-keyfile   Opaque   1      5m10s
```

Les valeurs des Secrets ne sont volontairement pas affichées (pas de `-o yaml` ni de
`base64 -d`) : la preuve ne doit pas révéler le mot de passe. Le fonctionnement est
prouvé indirectement : MongoDB démarre avec ces identifiants, et le tracker s'y connecte.

```console
$ kubectl logs -n fleetman deploy/fleetman-position-tracker | grep "Monitor thread"
… INFO 1 --- [-headless:27017] org.mongodb.driver.cluster : Monitor thread successfully connected to server …
```

### Aucun secret en clair dans l'historique Git

Vérification sur toutes les branches et tout l'historique :

```console
$ git log --all -p -- manifests/secrets | grep -E "^\+kind:"
+kind: SealedSecret
+kind: SealedSecret

$ git log --all -p -- manifests/secrets | grep -E "^\+ +(password|username|keyfile):" | cut -c1-40
+    password: AgCS6SbxVLTHndCqJ4MR8OUym
+    username: AgAY5ffwXP03M87hT+3XczpWj
+    keyfile: AgCYelkuD/WX+AUM7Jt6HIPUvJ
+    password: AgCPkY5XB8OXBsStSBE6QictZ
+    username: AgCejN0byxApz9x+ft4T9I4YI

$ git log --all -p | grep -cE "^\+kind: Secret$"
0

$ git log --all --oneline -- "*sealed-secrets-key-backup*" | wc -l
0
```

**Constat :**
- Seuls des `SealedSecret` ont été ajoutés dans `manifests/secrets`, jamais un `Secret`.
- Toutes les valeurs commitées, y compris l'ancienne version du mot de passe (avant le
  commit `e0569ab`), commencent par `Ag…` : ce sont des valeurs chiffrées.
- Aucun `kind: Secret` n'a été ajouté nulle part dans l'historique, et la sauvegarde de la
  clé privée n'a jamais été commitée.
- Le token GitHub utilisé par Argo CD est créé à la main dans le cluster (README, étape 5)
  et n'apparaît pas dans le dépôt.
