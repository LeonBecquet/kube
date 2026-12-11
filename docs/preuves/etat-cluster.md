# État du cluster de référence

## Nœuds

~~~
NAME                     STATUS   ROLES           AGE     VERSION   INTERNAL-IP   EXTERNAL-IP   OS-IMAGE                       KERNEL-VERSION                             CONTAINER-RUNTIME
fleetman-control-plane   Ready    control-plane   5h24m   v1.37.0   172.26.0.4    <none>        Debian GNU/Linux 13 (trixie)   6.6.87.2-microsoft-standard-WSL2 (amd64)   containerd://2.3.4
fleetman-worker          Ready    <none>          5h23m   v1.37.0   172.26.0.5    <none>        Debian GNU/Linux 13 (trixie)   6.6.87.2-microsoft-standard-WSL2 (amd64)   containerd://2.3.4
fleetman-worker2         Ready    <none>          5h23m   v1.37.0   172.26.0.2    <none>        Debian GNU/Linux 13 (trixie)   6.6.87.2-microsoft-standard-WSL2 (amd64)   containerd://2.3.4
fleetman-worker3         Ready    <none>          5h23m   v1.37.0   172.26.0.3    <none>        Debian GNU/Linux 13 (trixie)   6.6.87.2-microsoft-standard-WSL2 (amd64)   containerd://2.3.4
~~~

## Pods de l'application

~~~
NAME                                         READY   STATUS    RESTARTS   AGE    IP            NODE               NOMINATED NODE   READINESS GATES
fleetman-api-gateway-6794c4b594-tbcbk        1/1     Running   0          123m   10.244.2.7    fleetman-worker3   <none>           <none>
fleetman-api-gateway-6794c4b594-ts6ws        1/1     Running   0          123m   10.244.1.9    fleetman-worker    <none>           <none>
fleetman-mongodb-0                           1/1     Running   0          29m    10.244.1.14   fleetman-worker    <none>           <none>
fleetman-mongodb-1                           1/1     Running   0          29m    10.244.3.15   fleetman-worker2   <none>           <none>
fleetman-mongodb-2                           1/1     Running   0          29m    10.244.2.15   fleetman-worker3   <none>           <none>
fleetman-position-simulator-d79f9d6c-rpz5r   1/1     Running   0          115m   10.244.2.9    fleetman-worker3   <none>           <none>
fleetman-position-tracker-6596c44668-4pvkk   1/1     Running   0          13m    10.244.3.18   fleetman-worker2   <none>           <none>
fleetman-position-tracker-6596c44668-gk29p   1/1     Running   0          13m    10.244.2.16   fleetman-worker3   <none>           <none>
fleetman-queue-58f5d48446-kkplc              1/1     Running   0          156m   10.244.1.8    fleetman-worker    <none>           <none>
fleetman-web-app-6558499794-tnxfn            1/1     Running   0          13m    10.244.2.17   fleetman-worker3   <none>           <none>
fleetman-web-app-6558499794-v4vh6            1/1     Running   0          13m    10.244.3.17   fleetman-worker2   <none>           <none>
~~~

## Applications Argo CD

~~~
NAME                          SYNC STATUS   HEALTH STATUS
envoy-gateway                 Synced        Healthy
fleetman-api-gateway          Synced        Healthy
fleetman-gateway              Synced        Healthy
fleetman-mongodb              Synced        Healthy
fleetman-mongodb-secret       Synced        Healthy
fleetman-namespace            Synced        Healthy
fleetman-network-policies     Synced        Healthy
fleetman-position-simulator   Synced        Healthy
fleetman-position-tracker     Synced        Healthy
fleetman-queue                Synced        Healthy
fleetman-web-app              Synced        Healthy
root                          Synced        Healthy
sealed-secrets                Synced        Healthy
~~~

## Captures

### Argo CD : les 13 Applications Synced et Healthy

![Argo CD](argo_13.png)

### L'application dans le navigateur, via la Gateway

![Application via la Gateway](web_kube.png)
