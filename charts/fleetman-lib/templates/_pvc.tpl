{{- define "fleetman-lib.pvc" -}}
{{- $p := .Values.persistence | default dict -}}
{{- if $p.enabled }}
apiVersion: v1
kind: PersistentVolumeClaim
metadata:
  name: {{ include "fleetman-lib.fullname" . }}-data
  labels:
    {{- include "fleetman-lib.labels" . | nindent 4 }}
spec:
  accessModes:
    - ReadWriteOnce
  {{- with $p.storageClassName }}
  storageClassName: {{ . }}
  {{- end }}
  resources:
    requests:
      storage: {{ required "persistence.size est requis" $p.size }}
{{- end }}
{{- end -}}