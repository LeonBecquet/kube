# Preuve : helm lint sans erreur sur tous les charts

~~~
$ helm lint charts/fleetman-api-gateway
==> Linting C:\Users\leonb\kube\charts\fleetman-api-gateway
[INFO] Chart.yaml: icon is recommended

1 chart(s) linted, 0 chart(s) failed

$ helm lint charts/fleetman-lib
==> Linting C:\Users\leonb\kube\charts\fleetman-lib
[INFO] Chart.yaml: icon is recommended
[INFO] values.yaml: file does not exist

1 chart(s) linted, 0 chart(s) failed

$ helm lint charts/fleetman-mongodb
==> Linting C:\Users\leonb\kube\charts\fleetman-mongodb
[INFO] Chart.yaml: icon is recommended

1 chart(s) linted, 0 chart(s) failed

$ helm lint charts/fleetman-position-simulator
==> Linting C:\Users\leonb\kube\charts\fleetman-position-simulator
[INFO] Chart.yaml: icon is recommended

1 chart(s) linted, 0 chart(s) failed

$ helm lint charts/fleetman-position-tracker
==> Linting C:\Users\leonb\kube\charts\fleetman-position-tracker
[INFO] Chart.yaml: icon is recommended

1 chart(s) linted, 0 chart(s) failed

$ helm lint charts/fleetman-queue
==> Linting C:\Users\leonb\kube\charts\fleetman-queue
[INFO] Chart.yaml: icon is recommended

1 chart(s) linted, 0 chart(s) failed

$ helm lint charts/fleetman-web-app
==> Linting C:\Users\leonb\kube\charts\fleetman-web-app
[INFO] Chart.yaml: icon is recommended

1 chart(s) linted, 0 chart(s) failed

~~~
