{{/*
Nom du composant : nom du chart sans le prefixe "fleetman-" (fleetman-queue -> queue).
*/}}
{{- define "fleetman-lib.component" -}}
{{- .Chart.Name | trimPrefix "fleetman-" -}}
{{- end -}}

{{/*
Full name of the release objects: <release>-<chart>, unless the release name
already contains the chart name. Truncated to 63 chars (DNS label limit).
*/}}
{{- define "fleetman-lib.fullname" -}}
{{- if contains .Chart.Name .Release.Name -}}
{{- .Release.Name | trunc 63 | trimSuffix "-" -}}
{{- else -}}
{{- printf "%s-%s" .Release.Name .Chart.Name | trunc 63 | trimSuffix "-" -}}
{{- end -}}
{{- end -}}

{{/* Labels used to select the Pods. Must never change after the first install. */}}
{{- define "fleetman-lib.selectorLabels" -}}
app.kubernetes.io/name: {{ include "fleetman-lib.component" . }}
app.kubernetes.io/part-of: fleetman
{{- end -}}

{{/* Labels put on every object. */}}
{{- define "fleetman-lib.labels" -}}
{{ include "fleetman-lib.selectorLabels" . }}
app.kubernetes.io/instance: {{ .Release.Name }}
app.kubernetes.io/version: {{ (.Values.image | default dict).tag | default .Chart.AppVersion | quote }}
app.kubernetes.io/managed-by: {{ .Release.Service }}
helm.sh/chart: {{ printf "%s-%s" .Chart.Name .Chart.Version | replace "+" "_" | trunc 63 | trimSuffix "-" }}
{{- end -}}