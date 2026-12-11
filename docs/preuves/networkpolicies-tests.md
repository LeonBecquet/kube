# Preuve : les NetworkPolicies autorisent les flux prévus et bloquent le reste

Deux pods de test temporaires (image curlimages/curl, conformes au profil PSS restricted)
ont été lancés dans le namespace `fleetman` :

- `netpol-test-webapp` porte le label `app.kubernetes.io/name=web-app` : il reçoit les règles de la web-app ;
- `netpol-test-intrus` n'a aucun label : il ne reçoit que le deny-all et la règle DNS.

Chaque connexion a 3 secondes pour aboutir. Un timeout (code 28 de curl) signifie que la
NetworkPolicy a bloqué la connexion. Le nom DNS est bien résolu à chaque fois (pas d'erreur
« nom introuvable ») : le DNS reste autorisé, seule la connexion est bloquée.

~~~
netpol-test-webapp   -> http://fleetman-api-gateway:8080/                : AUTORISE (code HTTP 200)   [attendu : AUTORISE]
netpol-test-webapp   -> http://fleetman-position-tracker:8080/vehicles/  : BLOQUE (timeout)           [attendu : BLOQUE]
netpol-test-webapp   -> http://fleetman-mongodb:27017/                   : BLOQUE (timeout)           [attendu : BLOQUE]
netpol-test-intrus   -> http://fleetman-web-app:80/                      : BLOQUE (timeout)           [attendu : BLOQUE]
netpol-test-intrus   -> http://fleetman-mongodb:27017/                   : BLOQUE (timeout)           [attendu : BLOQUE]
~~~

Conclusion : même un pod qui se fait passer pour la web-app ne peut joindre que l'api-gateway ;
il ne peut ni sauter jusqu'au tracker, ni atteindre la base MongoDB. Un pod inconnu ne peut rien joindre.
L'application continue de fonctionner normalement avec ces règles (carte via la Gateway).