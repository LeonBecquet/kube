{{- define "fleetman-lib.pdb" -}}
{{- $p := .Values.podDisruptionBudget | default dict -}}
{{- if $p.enabled }}
apiVersion: policy/v1
kind: PodDisruptionBudget
metadata:
  name: {{ include "fleetman-lib.fullname" . }}
  labels:
    {{- include "fleetman-lib.labels" . | nindent 4 }}
spec:
  minAvailable: {{ $p.minAvailable | default 1 }}
  selector:
    matchLabels:
      {{- include "fleetman-lib.selectorLabels" . | nindent 6 }}
{{- end }}
{{- end -}}