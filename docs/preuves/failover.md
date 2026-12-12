# Preuve de panne d'un worker

Cluster kind `fleetman` (1 control-plane + 3 workers). Worker arrêté : `fleetman-worker2`.
Les heures sont celles du poste (Europe/Paris).

## Avant : pods du namespace fleetman (18:02:43)

```
$ kubectl get pods -n fleetman -o wide
NAME                                         READY   STATUS    RESTARTS   AGE   IP           NODE               NOMINATED NODE   READINESS GATES
fleetman-api-gateway-6794c4b594-7cvmc        1/1     Running   0          20m   10.244.1.7   fleetman-worker2   <none>           <none>
fleetman-api-gateway-6794c4b594-pg7sf        1/1     Running   0          20m   10.244.3.7   fleetman-worker    <none>           <none>
fleetman-mongodb-0                           1/1     Running   0          23m   10.244.2.6   fleetman-worker3   <none>           <none>
fleetman-mongodb-1                           1/1     Running   0          23m   10.244.1.5   fleetman-worker2   <none>           <none>
fleetman-mongodb-2                           1/1     Running   0          23m   10.244.3.6   fleetman-worker    <none>           <none>
fleetman-position-simulator-d79f9d6c-c7jp4   1/1     Running   0          18m   10.244.2.8   fleetman-worker3   <none>           <none>
fleetman-position-tracker-645bd5795-2cr2h    1/1     Running   0          18m   10.244.3.8   fleetman-worker    <none>           <none>
fleetman-position-tracker-645bd5795-4dxq6    1/1     Running   0          18m   10.244.1.8   fleetman-worker2   <none>           <none>
fleetman-queue-58f5d48446-kggck              1/1     Running   0          20m   10.244.2.7   fleetman-worker3   <none>           <none>
fleetman-web-app-74d964fb47-78z5z            1/1     Running   0          18m   10.244.2.9   fleetman-worker3   <none>           <none>
fleetman-web-app-74d964fb47-9fcw5            1/1     Running   0          18m   10.244.1.9   fleetman-worker2   <none>           <none>
```

## Arrêt de fleetman-worker2 (18:03:57)

```
$ docker stop fleetman-worker2
fleetman-worker2
```

## Le nœud passe NotReady (18:05:12)

```
$ kubectl get nodes
NAME                     STATUS     ROLES           AGE   VERSION
fleetman-control-plane   Ready      control-plane   15d   v1.37.0
fleetman-worker          Ready      <none>          15d   v1.37.0
fleetman-worker2         NotReady   <none>          15d   v1.37.0
fleetman-worker3         Ready      <none>          15d   v1.37.0
```

## Environ 30 s après NotReady : pods du namespace fleetman (18:07:02)

```
$ kubectl get pods -n fleetman -o wide
NAME                                         READY   STATUS        RESTARTS   AGE    IP            NODE               NOMINATED NODE   READINESS GATES
fleetman-api-gateway-6794c4b594-7cvmc        1/1     Terminating   0          24m    10.244.1.7    fleetman-worker2   <none>           <none>
fleetman-api-gateway-6794c4b594-dx6wt        1/1     Running       0          104s   10.244.2.11   fleetman-worker3   <none>           <none>
fleetman-api-gateway-6794c4b594-pg7sf        1/1     Running       0          24m    10.244.3.7    fleetman-worker    <none>           <none>
fleetman-mongodb-0                           1/1     Running       0          28m    10.244.2.6    fleetman-worker3   <none>           <none>
fleetman-mongodb-1                           1/1     Terminating   0          28m    10.244.1.5    fleetman-worker2   <none>           <none>
fleetman-mongodb-2                           1/1     Running       0          28m    10.244.3.6    fleetman-worker    <none>           <none>
fleetman-position-simulator-d79f9d6c-c7jp4   1/1     Running       0          22m    10.244.2.8    fleetman-worker3   <none>           <none>
fleetman-position-tracker-645bd5795-2cr2h    1/1     Running       0          22m    10.244.3.8    fleetman-worker    <none>           <none>
fleetman-position-tracker-645bd5795-4dxq6    1/1     Terminating   0          22m    10.244.1.8    fleetman-worker2   <none>           <none>
fleetman-position-tracker-645bd5795-4sdv4    1/1     Running       0          104s   10.244.2.12   fleetman-worker3   <none>           <none>
fleetman-queue-58f5d48446-kggck              1/1     Running       0          24m    10.244.2.7    fleetman-worker3   <none>           <none>
fleetman-web-app-74d964fb47-78z5z            1/1     Running       0          22m    10.244.2.9    fleetman-worker3   <none>           <none>
fleetman-web-app-74d964fb47-9fcw5            1/1     Terminating   0          22m    10.244.1.9    fleetman-worker2   <none>           <none>
fleetman-web-app-74d964fb47-ndn66            1/1     Running       0          104s   10.244.3.9    fleetman-worker    <none>           <none>
```

## L'application pendant la panne

Voir la video(appli-pendant-panne_vid.mp4) ou l'image(appli-pendant-panne_vid.png) prise environ 1 minute après la commande précédent.


## Membres MongoDB pendant la panne (18:13:57)

```
$ kubectl get pods -n fleetman -o wide
NAME                                         READY   STATUS        RESTARTS   AGE     IP            NODE               NOMINATED NODE   READINESS GATES
fleetman-api-gateway-6794c4b594-7cvmc        1/1     Terminating   0          31m     10.244.1.7    fleetman-worker2   <none>           <none>
fleetman-api-gateway-6794c4b594-dx6wt        1/1     Running       0          8m39s   10.244.2.11   fleetman-worker3   <none>           <none>
fleetman-api-gateway-6794c4b594-pg7sf        1/1     Running       0          31m     10.244.3.7    fleetman-worker    <none>           <none>
fleetman-mongodb-0                           1/1     Running       0          35m     10.244.2.6    fleetman-worker3   <none>           <none>
fleetman-mongodb-1                           1/1     Terminating   0          35m     10.244.1.5    fleetman-worker2   <none>           <none>
fleetman-mongodb-2                           1/1     Running       0          35m     10.244.3.6    fleetman-worker    <none>           <none>
fleetman-position-simulator-d79f9d6c-c7jp4   1/1     Running       0          29m     10.244.2.8    fleetman-worker3   <none>           <none>
fleetman-position-tracker-645bd5795-2cr2h    1/1     Running       0          29m     10.244.3.8    fleetman-worker    <none>           <none>
fleetman-position-tracker-645bd5795-4dxq6    1/1     Terminating   0          29m     10.244.1.8    fleetman-worker2   <none>           <none>
fleetman-position-tracker-645bd5795-4sdv4    1/1     Running       0          8m39s   10.244.2.12   fleetman-worker3   <none>           <none>
fleetman-queue-58f5d48446-kggck              1/1     Running       0          31m     10.244.2.7    fleetman-worker3   <none>           <none>
fleetman-web-app-74d964fb47-78z5z            1/1     Running       0          29m     10.244.2.9    fleetman-worker3   <none>           <none>
fleetman-web-app-74d964fb47-9fcw5            1/1     Terminating   0          29m     10.244.1.9    fleetman-worker2   <none>           <none>
fleetman-web-app-74d964fb47-ndn66            1/1     Running       0          8m39s   10.244.3.9    fleetman-worker    <none>           <none>
```

## Primaire MongoDB vu par le tracker (heures des logs en UTC) (18:14:09)

```
$ bash -c kubectl logs deploy/fleetman-position-tracker -n fleetman | grep -o "Discovered replica set primary [^ ]*"
Found 3 pods, using pod/fleetman-position-tracker-645bd5795-2cr2h
Discovered replica set primary fleetman-mongodb-0.fleetman-mongodb-headless:27017
```

## Redémarrage de fleetman-worker2 (18:14:27)

```
$ docker start fleetman-worker2
fleetman-worker2
```

## Le nœud est de nouveau Ready (18:15:46)

```
$ kubectl get nodes
NAME                     STATUS   ROLES           AGE   VERSION
fleetman-control-plane   Ready    control-plane   15d   v1.37.0
fleetman-worker          Ready    <none>          15d   v1.37.0
fleetman-worker2         Ready    <none>          15d   v1.37.0
fleetman-worker3         Ready    <none>          15d   v1.37.0
```

## Pods après le retour du worker (18:15:54)

```
$ kubectl get pods -n fleetman -o wide
NAME                                         READY   STATUS    RESTARTS   AGE   IP            NODE               NOMINATED NODE   READINESS GATES
fleetman-api-gateway-6794c4b594-dx6wt        1/1     Running   0          10m   10.244.2.11   fleetman-worker3   <none>           <none>
fleetman-api-gateway-6794c4b594-pg7sf        1/1     Running   0          33m   10.244.3.7    fleetman-worker    <none>           <none>
fleetman-mongodb-0                           1/1     Running   0          36m   10.244.2.6    fleetman-worker3   <none>           <none>
fleetman-mongodb-1                           1/1     Running   0          81s   10.244.1.2    fleetman-worker2   <none>           <none>
fleetman-mongodb-2                           1/1     Running   0          36m   10.244.3.6    fleetman-worker    <none>           <none>
fleetman-position-simulator-d79f9d6c-c7jp4   1/1     Running   0          31m   10.244.2.8    fleetman-worker3   <none>           <none>
fleetman-position-tracker-645bd5795-2cr2h    0/1     Running   0          31m   10.244.3.8    fleetman-worker    <none>           <none>
fleetman-position-tracker-645bd5795-4sdv4    0/1     Running   0          10m   10.244.2.12   fleetman-worker3   <none>           <none>
fleetman-queue-58f5d48446-kggck              1/1     Running   0          33m   10.244.2.7    fleetman-worker3   <none>           <none>
fleetman-web-app-74d964fb47-78z5z            1/1     Running   0          31m   10.244.2.9    fleetman-worker3   <none>           <none>
fleetman-web-app-74d964fb47-ndn66            1/1     Running   0          10m   10.244.3.9    fleetman-worker    <none>           <none>
```
