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

