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