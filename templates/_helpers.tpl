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
kontrol 31 (2026-08-10): bu chart'in KENDI baglanti bagimliligi olmayan,
minimal, tek-instance PostgreSQL StatefulSet'i icin adlar. Bitnami/harici
bir subchart DEGIL (CLAUDE.md Bolum 10: air-gapped'de her sey build/imaj
zamaninda sabitlenir, chart kurulumu sirasinda surpriz bir internet
bagimliligi olmamali) - sadece resmi `postgres` imajini calistiran kucuk bir
StatefulSet+Service+Secret ucuzu.
*/}}
{{- define "s3bridgetool.postgresql.fullname" -}}
{{- printf "%s-postgresql" (include "s3bridgetool.fullname" .) | trunc 63 | trimSuffix "-" }}
{{- end }}

{{- define "s3bridgetool.postgresql.secretName" -}}
{{- include "s3bridgetool.postgresql.fullname" . }}
{{- end }}

{{- define "s3bridgetool.postgresql.selectorLabels" -}}
app.kubernetes.io/name: {{ include "s3bridgetool.name" . }}-postgresql
app.kubernetes.io/instance: {{ .Release.Name }}
{{- end }}

{{- define "s3bridgetool.postgresql.labels" -}}
helm.sh/chart: {{ include "s3bridgetool.chart" . }}
{{ include "s3bridgetool.postgresql.selectorLabels" . }}
app.kubernetes.io/managed-by: {{ .Release.Service }}
{{- end }}

{{/*
Uygulamanin kullanacagi tam DSN. postgresql.enabled=true iken chart
tarafindan (asagidaki Secret icine) hesaplanir - parola Helm degerlerinden
gecer (secret.masterKey/jwtSecret ile AYNI kurulan desen: `required` ile
zorunlu kilinir, guvensiz bir varsayilan OLUSTURULMAZ).
*/}}
{{- define "s3bridgetool.postgresql.databaseUrl" -}}
{{- $password := required "postgresql.auth.password zorunludur (postgresql.enabled=true iken) - `openssl rand -base64 24` ile uretin. Guvensiz bir varsayilan sir OLUSTURULMAZ. DIKKAT: ilk kurulumdan sonra bu degeri SABIT tutun (degisirse DB'ye zaten yazilmis veriye erisim kopar)." .Values.postgresql.auth.password }}
{{- printf "postgresql+psycopg2://%s:%s@%s:5432/%s" .Values.postgresql.auth.username $password (include "s3bridgetool.postgresql.fullname" .) .Values.postgresql.auth.database }}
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
{{- if .Values.postgresql.enabled }}
{{- if not .Values.postgresql.auth.password }}
{{- fail "postgresql.enabled=true ise postgresql.auth.password zorunludur (`openssl rand -hex 24` ile uretin). Bu chart'in kendi baglanti bagimliligi olmayan, tek-instance PostgreSQL StatefulSet'ini KULLANMAK istemiyorsaniz (orn. OpenShift'te CloudNativePG/Crunchy gibi bir operator zaten varsa) postgresql.enabled=false birakip extraEnv/extraEnvFrom ile kendi baglanti bilginizi verin (README.md)." }}
{{- end }}
{{- if regexMatch "[@/:#? ]" .Values.postgresql.auth.password }}
{{- fail "postgresql.auth.password '@' ':' '/' '#' '?' veya bosluk icermemelidir - bu karakterler S3BT_DATABASE_URL DSN'inin kendi ayiricilariyla catisip baglantiyi sessizce bozar (bu, gercek bir test sirasinda bulundu - bkz. testler/2026.08.10 kontrol 31). `openssl rand -hex 24` (SADECE [0-9a-f] uretir) her zaman guvenlidir." }}
{{- end }}
{{- end }}
{{- end }}
