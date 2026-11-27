# 4KUBE: Mini projet ## Stockage de MongoDB et perte d'un nœud worker

### Le choix : un replica set de 3 membres

Le position-tracker enregistre chaque position dans MongoDB, mais il les relit aussi dans MongoDB pour répondre à `/vehicles/`, l'appel que fait la web-app pour afficher la carte. Si la base n'est plus joignable, la carte se vide. MongoDB est donc un point critique de l'application et pas seulement un historique.

Nous avions deux options :

1. une seule instance MongoDB sur un volume `local-path` ;
2. un replica set de 3 membres dans un StatefulSet, un membre par worker.

Avec la première option, le PersistentVolume est un dossier sur le disque d'un nœud précis, et il porte une `nodeAffinity` vers ce nœud. Si ce worker tombe, Kubernetes ne peut pas recréer le pod MongoDB ailleurs, puisque ses données sont restées sur le nœud perdu. Le pod reste en `Pending` jusqu'au retour du nœud, et l'application ne fonctionne plus pendant tout ce temps.

Nous avons donc choisi le replica set. Chaque membre a son propre PVC (`volumeClaimTemplates`), toujours en `local-path`, mais les données sont répliquées par MongoDB lui-même sur les 3 membres. Perdre un disque ne fait donc plus perdre les données.

### Comment c'est construit

Le chart `fleetman-mongodb` utilise le modèle StatefulSet que nous avons ajouté à `fleetman-lib`. Les points importants :

- un Service headless `fleetman-mongodb-headless` donne à chaque membre un nom DNS stable (`fleetman-mongodb-0.fleetman-mongodb-headless`, `-1`, `-2`) ;
- les `topologySpreadConstraints` de la library placent un membre par worker ;
- les membres s'authentifient entre eux avec un keyFile stocké dans le Secret scellé `fleetman-mongodb-keyfile`. MongoDB refuse un keyFile lisible par d'autres utilisateurs, alors un initContainer le recopie avec les droits 400 avant le démarrage ;
- l'utilisateur root est créé uniquement sur le membre 0 à partir du Secret `fleetman-mongodb-auth`. Les membres 1 et 2 démarrent vides, sinon MongoDB refuse de les ajouter au replica set, puis ils récupèrent l'utilisateur par réplication ;
- un Job (hook PostSync d'Argo CD) initialise le replica set `rs0`. Il vérifie d'abord avec `rs.status()` si c'est déjà fait, on peut donc le rejouer à chaque synchronisation sans risque ;
- un PodDisruptionBudget avec `minAvailable: 2` empêche un drain de retirer plus d'un membre à la fois ;
- MongoDB 8.0.34 (tag figé), non-root (UID 10001), rootfs en lecture seule, `/data/db` sur le PVC, `/data/configdb` et `/tmp` en emptyDir.

Côté tracker, on ne donne plus un seul hôte mais l'URI du replica set, avec les 3 membres et `replicaSet=rs0`. Le driver trouve lui-même le primaire et bascule automatiquement s'il change. Le mot de passe est lu dans le Secret et injecté dans l'URI avec la syntaxe `$(MONGO_PASSWORD)` de Kubernetes.

Nous avons vérifié avant de choisir que le driver Java 4.6.1 embarqué par Spring Boot 2.7.7 fonctionne bien avec MongoDB 8.0 et l'authentification. Il n'est officiellement testé que jusqu'à MongoDB 6.0.

### Ce qui se passe si un worker tombe

#### MongoDB

Le membre qui tournait sur ce nœud disparaît. Il reste 2 membres sur 3, la majorité est conservée. Si le membre perdu était le primaire, les deux autres en élisent un nouveau en une dizaine de secondes, et le driver du tracker bascule dessus sans redémarrage. Pendant ce court moment, les écritures peuvent échouer et la carte peut se figer quelques secondes. Le membre perdu reste en `Pending` (son volume local est sur le nœud arrêté) et rejoint le replica set tout seul au retour du nœud, en rattrapant ce qu'il a manqué. Si un deuxième worker tombait, il ne resterait qu'un membre sur 3, sans majorité : MongoDB passerait en lecture seule. Notre installation tolère donc la perte d'un seul worker à la fois.

#### La queue ActiveMQ

Elle n'a qu'une seule réplique et son dossier `data` est en emptyDir. Si son worker tombe, le pod est évacué au bout de 30 secondes (tolérances `not-ready` et `unreachable` réglées à 30 s dans la library, au lieu de 300 s par défaut), puis recréé sur un autre nœud. Les messages en attente dans la queue au moment de la panne sont perdus. Nous l'assumons : ce sont des positions GPS qui deviennent fausses en quelques secondes, et le simulator en renvoie en continu. On perd donc environ une minute de positions dans l'historique, puis tout repart. Si les positions ne réapparaissent pas, un redémarrage de la queue suffit (problème connu, indiqué dans le sujet).

#### Les autres composants

L'api-gateway, la web-app et le tracker ont 2 réplicas, répartis sur des nœuds différents et protégés par un PodDisruptionBudget. La réplique restante continue de servir pendant que Kubernetes recrée l'autre sur un nœud sain.

### Preuves

Les commandes et captures sont dans `docs/preuves/` :

- `rs.status()` avant la panne : 1 PRIMARY et 2 SECONDARY ;
- arrêt ou drain du worker qui porte le primaire, puis nouvel `rs.status()` avec un nouveau PRIMARY ;
- la carte qui continue d'afficher les véhicules pendant la panne ;
- le membre perdu qui revient en SECONDARY quand le nœud est relancé.
- les logs du tracker qui découvre le primaire du replica set au démarrage :

  ![Logs du tracker connecté au replica set](docs/preuves/mongodb-tracker-replicaset.png)
- les logs du tracker qui découvre le primaire du replica set au démarrage :

  ![Logs du tracker connecté au replica set](docs/preuves/mongodb-tracker-replicaset.png)
