{{/*
Chart adi (nameOverride ile degistirilebilir).
*/}}
{{- define "s3bridgetool.name" -}}
{{- default .Chart.Name .Values.nameOverride | trunc 63 | trimSuffix "-" }}
{{- end }}

{{/*
Kaynak adlarinda kullanilan tam ad. fullnameOverride verilmemisse release
adi + chart adindan turetilir (release adi zaten chart adini iceriyorsa
tekrar eklenmez).
*/}}
{{- define "s3bridgetool.fullname" -}}
{{- if .Values.fullnameOverride }}
{{- .Values.fullnameOverride | trunc 63 | trimSuffix "-" }}
{{- else }}
{{- $name := default .Chart.Name .Values.nameOverride }}
{{- if contains $name .Release.Name }}
{{- .Release.Name | trunc 63 | trimSuffix "-" }}
{{- else }}
{{- printf "%s-%s" .Release.Name $name | trunc 63 | trimSuffix "-" }}
{{- end }}
{{- end }}
{{- end }}

{{/*
Chart adi + versiyonu (chart etiketi icin).
*/}}
{{- define "s3bridgetool.chart" -}}
{{- printf "%s-%s" .Chart.Name .Chart.Version | replace "+" "_" | trunc 63 | trimSuffix "-" }}
{{- end }}

{{/*
Ortak etiketler.
*/}}
{{- define "s3bridgetool.labels" -}}
helm.sh/chart: {{ include "s3bridgetool.chart" . }}
{{ include "s3bridgetool.selectorLabels" . }}
app.kubernetes.io/version: {{ .Values.image.tag | default .Chart.AppVersion | quote }}
app.kubernetes.io/managed-by: {{ .Release.Service }}
{{- end }}

{{/*
Secici etiketler - Deployment/Service arasinda SABIT kalmalidir, upgrade'de degismez.
*/}}
{{- define "s3bridgetool.selectorLabels" -}}
app.kubernetes.io/name: {{ include "s3bridgetool.name" . }}
app.kubernetes.io/instance: {{ .Release.Name }}
{{- end }}

{{/*
Konteynerin kullanacagi imaj referansi.
*/}}
{{- define "s3bridgetool.image" -}}
{{- $tag := .Values.image.tag | default .Chart.AppVersion }}
{{- printf "%s:%s" .Values.image.repository $tag }}
{{- end }}

{{/*
Pod'a S3BT_MASTER_KEY/S3BT_JWT_SECRET saglayan Secret'in adi (chart'in
olusturdugu ya da kullaniciya ait mevcut bir Secret).
*/}}
{{- define "s3bridgetool.secretName" -}}
{{- if .Values.secret.existingSecretName }}
{{- .Values.secret.existingSecretName }}
{{- else }}
{{- include "s3bridgetool.fullname" . }}
{{- end }}
{{- end }}

{{/*
Kalici veri hacmi icin PVC adi (existingClaim verilmisse onu kullanir).
*/}}
{{- define "s3bridgetool.pvcName" -}}
{{- if .Values.persistence.existingClaim }}
{{- .Values.persistence.existingClaim }}
{{- else }}
{{- printf "%s-data" (include "s3bridgetool.fullname" .) }}
{{- end }}
{{- end }}

{{/*
route.enabled ve ingress.enabled ayni anda true olamaz - ikisi de kumeye
disaridan giris yolu ekler ve OCP'de Route tercih edilir (CLAUDE.md Bolum 2).
Deployment her zaman render edildigi icin kontrol oradan cagrilir.
*/}}
{{- define "s3bridgetool.validate" -}}
{{- if and .Values.route.enabled .Values.ingress.enabled }}
{{- fail "route.enabled ve ingress.enabled ayni anda true olamaz: OpenShift'te route.enabled, duz Kubernetes/AKS'te ingress.enabled kullanin (deploy/helm/s3bridgetool/README.md)." }}
{{- end }}
{{- if and .Values.secret.create .Values.secret.existingSecretName }}
{{- fail "secret.create=true ve secret.existingSecretName ayni anda verilemez: ya chart'in Secret olusturmasina izin verin (create: true, existingSecretName bos) ya da mevcut bir Secret'a referans verin (create: false, existingSecretName dolu)." }}
{{- end }}
{{- if not .Values.secret.create }}
{{- if not .Values.secret.existingSecretName }}
{{- fail "secret.create=false ise secret.existingSecretName zorunludur (onceden olusturulmus S3BT_MASTER_KEY/S3BT_JWT_SECRET Secret'inin adi)." }}
{{- end }}
{{- end }}
{{- end }}
