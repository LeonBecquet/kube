# Preuve : un commit déploie un changement

Aucune commande kubectl ni helm n'a été lancée entre l'avant et l'après :
seul le commit sur `main` a déclenché le redéploiement par Argo CD.

## Avant : fleetman-queue ne démarre pas (dossier de données non inscriptible)

~~~
$ kubectl get pods -n fleetman
NAME                              READY   STATUS    RESTARTS   AGE
fleetman-queue-7d9fb9bbbf-524nc   0/1     Running   0          55s

$ kubectl logs -n fleetman deploy/fleetman-queue
/apache-activemq-5.17.3//data/activemq.pid: Read-only file system
~~~

## Le commit

~~~
7445f64 fix(fleetman-queue): writableDirs vers /apache-activemq-5.17.3/data et /tmp
~~~

## Après : Argo CD a recréé le pod avec la nouvelle configuration

~~~
$ kubectl get pods -n fleetman
NAME                              READY   STATUS    RESTARTS   AGE
fleetman-queue-58f5d48446-kkplc   1/1     Running   0          15m

$ kubectl logs -n fleetman deploy/fleetman-queue
INFO | Apache ActiveMQ 5.17.3 (localhost, ...) started

$ kubectl get applications -n argocd
fleetman-queue       Synced        Healthy
~~~

Le nom du pod a changé (nouveau ReplicaSet `58f5d48446`) : Argo CD a appliqué
le chart modifié dans les 30 secondes suivant le push.