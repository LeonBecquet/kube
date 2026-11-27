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
avec la version `v1.37` comme les nœuds du cluster. Le label
`kubernetes.io/metadata.name=fleetman`, ajouté automatiquement par Kubernetes,
servira de sélecteur dans les NetworkPolicies.


## 2. Un pod non conforme est refusé à l'admission


**Objectif :** montrer que `enforce: restricted` bloque un pod sans securityContext,
et obtenir la liste des champs à imposer dans `fleetman-lib`.

```console
$ kubectl run test-pss --image=supinfo4kube/queue:1.1.0 -n fleetman --dry-run=server
Error from server (Forbidden): pods "test-pss" is forbidden: violates PodSecurity "restricted:v1.37": allowPrivilegeEscalation != false (container "test-pss" must set securityContext.allowPrivilegeEscalation=false), unrestricted capabilities (container "test-pss" must set securityContext.capabilities.drop=["ALL"]), runAsNonRoot != true (pod or container "test-pss" must set securityContext.runAsNonRoot=true), seccompProfile (pod or container "test-pss" must set securityContext.seccompProfile.type to "RuntimeDefault" or "Localhost")
```

**Constat :** l'admission refuse le pod et liste les champs manquants :
`allowPrivilegeEscalation`, `capabilities.drop`, `runAsNonRoot`, `seccompProfile`.


## 3. Les images tournent en non-root avec un rootfs en lecture seule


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

