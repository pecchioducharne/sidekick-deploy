{{- define "sidekick.fullname" -}}
{{- if contains .Chart.Name .Release.Name -}}{{ .Release.Name | trunc 50 | trimSuffix "-" }}{{- else -}}{{ printf "%s-%s" .Release.Name .Chart.Name | trunc 50 | trimSuffix "-" }}{{- end -}}
{{- end -}}

{{- define "sidekick.labels" -}}
app.kubernetes.io/name: {{ .Chart.Name }}
app.kubernetes.io/instance: {{ .Release.Name }}
app.kubernetes.io/version: {{ .Chart.AppVersion | quote }}
app.kubernetes.io/managed-by: {{ .Release.Service }}
helm.sh/chart: {{ printf "%s-%s" .Chart.Name .Chart.Version }}
{{- end -}}

{{- define "sidekick.selector" -}}
app.kubernetes.io/name: {{ .root.Chart.Name }}
app.kubernetes.io/instance: {{ .root.Release.Name }}
app.kubernetes.io/component: {{ .component }}
{{- end -}}

{{- define "sidekick.image" -}}
{{- if .Values.image.digest -}}
{{ .Values.image.repository }}@{{ .Values.image.digest }}
{{- else if .Values.image.tag -}}
{{ .Values.image.repository }}:{{ .Values.image.tag }}
{{- else -}}
{{- fail "Set image.digest (sha256:...) or, for development only, image.tag." -}}
{{- end -}}
{{- end -}}

{{- define "sidekick.host" -}}
{{- required "Set publicHost to the DNS name browsers use." .Values.publicHost | lower -}}
{{- end -}}

{{/* The pinned model for the selected profile and runtime, from the same table the image carries. */}}
{{- define "sidekick.model" -}}
{{- $catalog := .Files.Get "files/models.json" | fromJson -}}
{{- $profile := index $catalog.profiles .Values.model.profile | default dict -}}
{{- $pinned := index $profile .Values.model.runtime | default dict -}}
{{- if not $pinned.model_id -}}
{{- fail (printf "Model profile %s has no %s build in files/models.json." .Values.model.profile .Values.model.runtime) -}}
{{- end -}}
{{- toJson $pinned -}}
{{- end -}}

{{- define "sidekick.podSecurity" -}}
runAsNonRoot: true
{{- if not .root.Values.openshift }}
runAsUser: {{ .uid }}
runAsGroup: {{ .gid | default 0 }}
fsGroup: {{ .gid | default 0 }}
fsGroupChangePolicy: OnRootMismatch
{{- end }}
seccompProfile:
  type: RuntimeDefault
{{- end -}}

{{- define "sidekick.containerSecurity" -}}
allowPrivilegeEscalation: false
readOnlyRootFilesystem: {{ .readOnly | default false }}
capabilities:
  drop: ["ALL"]
{{- end -}}

{{- define "sidekick.databaseSecret" -}}
{{- if .Values.database.existingSecret -}}{{ .Values.database.existingSecret }}{{- else -}}{{ include "sidekick.fullname" . }}-database{{- end -}}
{{- end -}}
