# Preuve : une modification manuelle est corrigée (self-heal)

Le dépôt fixe `replicaCount: 1` pour fleetman-queue. On passe manuellement à 3 réplicas,
sans commit : Argo CD détecte l'écart et remet l'état décrit dans Git.

~~~
$ kubectl get deploy fleetman-queue -n fleetman
NAME             READY   UP-TO-DATE   AVAILABLE   AGE
fleetman-queue   1/1     1            1           48m

$ kubectl scale deploy fleetman-queue -n fleetman --replicas=3
deployment.apps/fleetman-queue scaled

$ kubectl get deploy fleetman-queue -n fleetman
NAME             READY   UP-TO-DATE   AVAILABLE   AGE
fleetman-queue   1/3     1            1           48m

# moins de 5 secondes plus tard
$ kubectl get deploy fleetman-queue -n fleetman
NAME             READY   UP-TO-DATE   AVAILABLE   AGE
fleetman-queue   1/1     1            1           48m

$ kubectl get application fleetman-queue -n argocd -o jsonpath="{.status.operationState.message} {.status.operationState.finishedAt}"
successfully synced (all tasks run) 2026-11-27T13:39:12Z
~~~

La synchronisation automatique (`selfHeal: true`) a annulé la modification manuelle
en quelques secondes : le dépôt Git reste l'unique source de vérité.