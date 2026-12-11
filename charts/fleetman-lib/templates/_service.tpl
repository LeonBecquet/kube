{{- define "fleetman-lib.service" -}}
{{- if .Values.ports }}
apiVersion: v1
kind: Service
metadata:
  name: {{ include "fleetman-lib.fullname" . }}
  labels:
    {{- include "fleetman-lib.labels" . | nindent 4 }}
spec:
  type: ClusterIP
  selector:
    {{- include "fleetman-lib.selectorLabels" . | nindent 4 }}
  ports:
    {{- range .Values.ports }}
    - name: {{ .name }}
      port: {{ .servicePort | default .containerPort }}
      targetPort: {{ .name }}
    {{- end }}
{{- end }}
{{- end -}}

{{/*
Service headless pour un StatefulSet : pas d'IP virtuelle, le DNS renvoie
directement l'IP de chaque pod (<release>-0.<release>-headless).
publishNotReadyAddresses : les membres doivent se joindre avant d'etre prets.
*/}}
{{- define "fleetman-lib.headlessService" -}}
apiVersion: v1
kind: Service
metadata:
  name: {{ include "fleetman-lib.fullname" . }}-headless
  labels:
    {{- include "fleetman-lib.labels" . | nindent 4 }}
spec:
  clusterIP: None
  publishNotReadyAddresses: true
  selector:
    {{- include "fleetman-lib.selectorLabels" . | nindent 4 }}
  ports:
    {{- range .Values.ports }}
    - name: {{ .name }}
      port: {{ .servicePort | default .containerPort }}
      targetPort: {{ .name }}
    {{- end }}
{{- end -}}
