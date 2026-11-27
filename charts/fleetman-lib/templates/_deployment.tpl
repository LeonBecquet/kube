{{- define "fleetman-lib.deployment" -}}
{{- $image := .Values.image | default dict -}}
{{- $repository := required "image.repository est requis" $image.repository -}}
{{- $tag := required "image.tag est requis (tag fige)" $image.tag | toString -}}
{{- if eq $tag "latest" -}}
{{- fail "image.tag ne doit jamais etre latest" -}}
{{- end -}}
{{- $resources := .Values.resources | default dict -}}
{{- $_ := required "resources.requests est requis" $resources.requests -}}
{{- $_ = required "resources.limits est requis" $resources.limits -}}
{{- $replicas := 2 -}}
{{- if hasKey .Values "replicaCount" -}}
{{- $replicas = .Values.replicaCount -}}
{{- end -}}
{{- $sc := .Values.securityContext | default dict -}}
{{- $writableDirs := .Values.writableDirs | default list -}}
{{- $persistence := .Values.persistence | default dict -}}
{{- $fullname := include "fleetman-lib.fullname" . -}}
apiVersion: apps/v1
kind: Deployment
metadata:
  name: {{ $fullname }}
  labels:
    {{- include "fleetman-lib.labels" . | nindent 4 }}
spec:
  replicas: {{ $replicas }}
  {{- if $persistence.enabled }}
  strategy:
    type: Recreate
  {{- end }}
  selector:
    matchLabels:
      {{- include "fleetman-lib.selectorLabels" . | nindent 6 }}
  template:
    metadata:
      labels:
        {{- include "fleetman-lib.selectorLabels" . | nindent 8 }}
    spec:
      securityContext:
        runAsNonRoot: true
        runAsUser: {{ $sc.runAsUser | default 10001 }}
        runAsGroup: {{ $sc.runAsGroup | default 10001 }}
        fsGroup: {{ $sc.fsGroup | default 10001 }}
        seccompProfile:
          type: RuntimeDefault
      {{- with .Values.nodeSelector }}
      nodeSelector:
        {{- toYaml . | nindent 8 }}
      {{- end }}
      topologySpreadConstraints:
        - maxSkew: 1
          topologyKey: kubernetes.io/hostname
          whenUnsatisfiable: DoNotSchedule
          nodeTaintsPolicy: Honor
          labelSelector:
            matchLabels:
              {{- include "fleetman-lib.selectorLabels" . | nindent 14 }}
          matchLabelKeys:
            - pod-template-hash
      tolerations:
        - key: node.kubernetes.io/unreachable
          operator: Exists
          effect: NoExecute
          tolerationSeconds: 30
        - key: node.kubernetes.io/not-ready
          operator: Exists
          effect: NoExecute
          tolerationSeconds: 30
      containers:
        - name: {{ include "fleetman-lib.component" . }}
          image: "{{ $repository }}:{{ $tag }}"
          imagePullPolicy: IfNotPresent
          {{- with .Values.command }}
          command:
            {{- toYaml . | nindent 12 }}
          {{- end }}
          {{- with .Values.args }}
          args:
            {{- toYaml . | nindent 12 }}
          {{- end }}
          {{- with .Values.ports }}
          ports:
            {{- range . }}
            - name: {{ .name }}
              containerPort: {{ .containerPort }}
            {{- end }}
          {{- end }}
          {{- with .Values.env }}
          env:
            {{- toYaml . | nindent 12 }}
          {{- end }}
          {{- with .Values.livenessProbe }}
          livenessProbe:
            {{- toYaml . | nindent 12 }}
          {{- end }}
          {{- with .Values.readinessProbe }}
          readinessProbe:
            {{- toYaml . | nindent 12 }}
          {{- end }}
          resources:
            {{- toYaml $resources | nindent 12 }}
          securityContext:
            allowPrivilegeEscalation: false
            readOnlyRootFilesystem: true
            capabilities:
              drop:
                - ALL
          {{- if or $writableDirs $persistence.enabled .Values.extraVolumeMounts }}
          volumeMounts:
            {{- range $writableDirs }}
            - name: {{ .name }}
              mountPath: {{ .mountPath }}
            {{- end }}
            {{- if $persistence.enabled }}
            - name: persistent-data
              mountPath: {{ required "persistence.mountPath est requis" $persistence.mountPath }}
            {{- end }}
            {{- with .Values.extraVolumeMounts }}
            {{- toYaml . | nindent 12 }}
            {{- end }}
          {{- end }}
      {{- if or $writableDirs $persistence.enabled .Values.extraVolumes }}
      volumes:
        {{- range $writableDirs }}
        - name: {{ .name }}
          emptyDir: {}
        {{- end }}
        {{- if $persistence.enabled }}
        - name: persistent-data
          persistentVolumeClaim:
            claimName: {{ $fullname }}-data
        {{- end }}
        {{- with .Values.extraVolumes }}
        {{- toYaml . | nindent 8 }}
        {{- end }}
      {{- end }}
{{- end -}}