# s3bridgetool Helm Chart

S3 uyumlu object storage ortamlari (AWS S3, MinIO, Ceph RGW, NooBaa, ...)
arasinda denetlenebilir veri tasima ve dogrulama araci icin Helm chart'i.
Uygulamanin kendi kaynak kodu ayri bir depoda tutuluyor; bu depo sadece
dagitim/paketleme ile ilgilenir.

Bu chart, uc farkli hedef ortam icin ornek degerler dosyasi sunar:
`values-openshift.yaml` (OpenShift Route), `values-kubernetes.yaml` ve
`values-aks.yaml` (Ingress).

## Kurulum (Artifact Hub / yayinlanan repo)

```bash
helm repo add s3bridgetool https://sergenaras.github.io/s3bridgetool-charts/
helm repo update
helm search repo s3bridgetool
```

## Gereksinimler

- Helm 3.9+
- Bir Kubernetes kumesi: OpenShift (OCP), duz Kubernetes ya da AKS
- Onceden build edilip erisilebilir bir registry'ye push edilmis
  `s3bridgetool` imaji
- Duz Kubernetes/AKS icin: kurulu bir Ingress Controller (OCP'de buna
  gerek yok, Route kullanilir)

## Hizli baslangic

Sirlari once uretin (bu degerler **ilk kurulumdan sonra sabit kalmalidir** -
bkz. asagidaki "Sirlar" bolumu). `POSTGRES_PASSWORD` **hex** olarak uretilir
(base64 DEGIL) - `/` `+` `=` gibi karakterler baglanti string'ini sessizce
bozar (bkz. asagidaki "PostgreSQL" bolumu, kontrol 31):

```bash
MASTER_KEY="$(openssl rand -base64 32)"
JWT_SECRET="$(openssl rand -base64 32)"
POSTGRES_PASSWORD="$(openssl rand -hex 24)"
```

### OpenShift

Butun ornek degerler dosyalari (bu bolumdeki uc platform da) gomulu, tek-
instance PostgreSQL'i **varsayilan olarak acar** (`postgresql.enabled: true`
- kontrol 31, bkz. asagidaki "PostgreSQL" bolumu). OpenShift'te bu ekstra
bir izin adimi gerektirir:

```bash
oc adm policy add-scc-to-user anyuid -z default -n s3bridgetool

helm install s3bridgetool s3bridgetool/s3bridgetool \
  -n s3bridgetool --create-namespace \
  -f values-openshift.yaml \
  --set image.repository=<DEĞİŞTİR-registry-adresi> \
  --set image.tag=<DEĞİŞTİR-imaj-etiketi> \
  --set route.host=<DEĞİŞTİR-alan-adi> \
  --set-string secret.masterKey="$MASTER_KEY" \
  --set-string secret.jwtSecret="$JWT_SECRET" \
  --set-string postgresql.auth.password="$POSTGRES_PASSWORD"
```

> Kumenizde zaten sertifikali bir PostgreSQL operatoru (CloudNativePG,
> Crunchy) calisiyorsa `anyuid` vermek yerine `--set postgresql.enabled=false`
> yapip "PostgreSQL" bolumundeki harici-DB talimatlarini izleyin - cogu
> kurumsal OCP shop'u icin bu daha dogru yoldur.

### Duz Kubernetes

```bash
helm install s3bridgetool s3bridgetool/s3bridgetool \
  -n s3bridgetool --create-namespace \
  -f values-kubernetes.yaml \
  --set image.repository=<DEĞİŞTİR-registry-adresi> \
  --set image.tag=<DEĞİŞTİR-imaj-etiketi> \
  --set ingress.host=<DEĞİŞTİR-alan-adi> \
  --set-string secret.masterKey="$MASTER_KEY" \
  --set-string secret.jwtSecret="$JWT_SECRET" \
  --set-string postgresql.auth.password="$POSTGRES_PASSWORD"
```

### AKS

```bash
helm install s3bridgetool s3bridgetool/s3bridgetool \
  -n s3bridgetool --create-namespace \
  -f values-aks.yaml \
  --set image.repository=<DEĞİŞTİR-ACR-adresi> \
  --set image.tag=<DEĞİŞTİR-imaj-etiketi> \
  --set ingress.host=<DEĞİŞTİR-alan-adi> \
  --set-string secret.masterKey="$MASTER_KEY" \
  --set-string secret.jwtSecret="$JWT_SECRET" \
  --set-string postgresql.auth.password="$POSTGRES_PASSWORD"
```

> Bu depoyu klonlayip yerelden kurmak isterseniz `s3bridgetool/s3bridgetool`
> yerine chart'in bulundugu dizini (`.`) verin: `helm install s3bridgetool . -n ...`
> `values-*.yaml` dosyalari da repo kokunde.

Kurulumdan sonra erisim/izleme talimatlari icin `helm install` ciktisindaki
NOTES bolumune bakin (istediginiz zaman `helm get notes s3bridgetool -n
s3bridgetool` ile tekrar gorebilirsiniz).

## Degerler (values.yaml)

| Anahtar | Varsayilan | Aciklama |
|---|---|---|
| `image.repository` | `s3bridgetool` | **DEĞİŞTİR.** Registry adresi (Harbor/ACR/OCP dahili registry/quay.io). |
| `image.tag` | `""` | Bos ise `Chart.yaml` icindeki `appVersion` kullanilir. |
| `image.pullPolicy` | `IfNotPresent` | |
| `imagePullSecrets` | `[]` | Private registry icin pull secret listesi. |
| `service.type` / `service.port` | `ClusterIP` / `8000` | |
| `route.enabled` | `false` | **OpenShift.** `true` yapin, `route.host` **DEĞİŞTİR**. `ingress.enabled` ile ayni anda acilamaz. |
| `ingress.enabled` | `false` | **Duz Kubernetes/AKS.** `true` yapin, `ingress.className`/`ingress.host` **DEĞİŞTİR**. |
| `persistence.enabled` | `true` | Uygulamanin katalog snapshot'lari + job log'lari (+ `postgresql.enabled=false` ise SQLite DB) icin tek PVC. |
| `persistence.size` | `10Gi` | **DEĞİŞTİR** — beklenen veri hacmine gore. |
| `persistence.storageClassName` | `""` (kume varsayilani) | AKS: `managed-csi`, OCP/ODF: `ocs-storagecluster-ceph-rbd` gibi. |
| `persistence.existingClaim` | `""` | Doluysa chart PVC olusturmaz, mevcut PVC'yi kullanir. |
| `secret.create` | `true` | `false` ise `secret.existingSecretName` zorunludur. |
| `secret.masterKey` / `secret.jwtSecret` | `""` | **DEĞİŞTİR — zorunlu.** `openssl rand -base64 32`. Bos birakilirsa `helm install/upgrade` **hata verir** (guvensiz varsayilan sir olusturulmaz). |
| `secret.existingSecretName` | `""` | Sirlari harici yonetiyorsaniz (Sealed Secrets, Vault) mevcut Secret adi. |
| `postgresql.enabled` | `false` (temel `values.yaml`) / `true` (uc platform ornek dosyasinda) | Gomulu, tek-instance PostgreSQL StatefulSet'i acar/kapatir - bkz. asagidaki "PostgreSQL" bolumu. |
| `postgresql.auth.password` | `""` | **DEĞİŞTİR — `postgresql.enabled=true` ise zorunlu.** `openssl rand -hex 24` (base64 DEGIL). |
| `postgresql.persistence.size` | `20Gi` | **DEĞİŞTİR** — beklenen katalog nesnesi hacmine gore (CLAUDE.md Bolum 4). |
| `extraEnv` / `extraEnvFrom` | `[]` | Ek ortam degiskenleri (orn. harici/operator-yonetimli PostgreSQL DSN'i - `postgresql.enabled=false` ile birlikte). |
| `resources` | `250m/256Mi` istek, `1/1Gi` limit | **DEĞİŞTİR** — yuk profilinize gore. |
| `podSecurityContext` / `containerSecurityContext` | nonroot, read-only rootfs, `RuntimeDefault` seccomp | Uygulama imaji sabit UID 10001/GID 0 ile calisir; degistirmeniz gerekmez. |
| `nodeSelector` / `tolerations` / `affinity` | `{}` / `[]` / `{}` | |

`replicaCount` **bilerek values'ta yok** — Deployment icinde `1` olarak
sabitlenmistir. Bu chart'in job supervisor mimarisi (her is ayri OS
process, AYNI pod icinde) coklu pod yatay olcekleme icin tasarlanmadi -
`postgresql.enabled=true` ile bile bu deger degismez, sadece AYNI pod
icindeki eszamanli is yukunun DB kilitlenmesi riski ortadan kalkar.

## PostgreSQL

**kontrol 31 (2026-08-10) saha bulgusu:** gercek bir OpenShift'te (Ceph
RBD PVC), SQLite'in tek-yazicili kilidi **veri boyutundan bagimsiz olarak**
onlarca saniyelik gecikmeye/zaman asimina yol acabiliyor - bos/kucuk bir
veritabaninda bile, sadece bu chart'in tasarladigi "her is ayri process"
(replicaCount=1, AYNI pod icinde) mimarisi altinda. Bu artik "2M+ satirlik
buyuk veri seti"nde bir sonraki adim degil, **pod olarak calisan HER
kurulum icin bastan onerilen yapilandirma**. Uc ornek degerler dosyasi
(`values-openshift.yaml`, `values-kubernetes.yaml`, `values-aks.yaml`) bu
yuzden `postgresql.enabled: true`'yu VARSAYILAN olarak acar; sadece temel
`values.yaml` (kutuphanesel varsayilan, var olan bir SQLite kurulumunun
`helm upgrade` sirasinda SESSIZCE etkilenmemesi icin) `false` kalir.

Uc secenek vardir:

1. **Gomulu PostgreSQL (onerilen, varsayilan)** — `postgresql.enabled: true`.
   Chart, resmi `postgres` imajini calistiran KENDI minimal, tek-instance
   StatefulSet+Service+Secret'ini kurar (Bitnami/harici bir subchart
   DEGIL - CLAUDE.md Bolum 10 "air-gapped'de surpriz internet bagimliligi
   yok" ilkesiyle tutarli; siz sadece `postgresql.image.repository`'yi
   kendi air-gapped registry'nize mirror'lamaniz yeterli).
   **OpenShift'te ek adim gerekir:** resmi postgres imaji sabit UID/GID
   999 kullanir, OCP'nin varsayilan restricted SCC'si bunu reddeder:
   ```bash
   oc adm policy add-scc-to-user anyuid -z default -n <namespace>
   ```
   Duz Kubernetes/AKS'te bu adima gerek YOKTUR (SCC yok, standart Pod
   Security Standards fixed non-root UID'e izin verir).

2. **Harici/operator-yonetimli PostgreSQL** — `postgresql.enabled: false`
   (temel varsayilan) + `extraEnvFrom` ile operatorunuzun (CloudNativePG,
   Crunchy - ikisi de OCP-sertifikali) urettigi baglanti Secret'ina
   referans verin:
   ```yaml
   postgresql:
     enabled: false
   extraEnvFrom:
     - secretRef:
         name: my-cloudnativepg-cluster-app   # operatorunuzun urettigi Secret, S3BT_DATABASE_URL anahtarini icermeli
   ```
   Secret'inizde anahtar adi `S3BT_DATABASE_URL` degilse (orn. operatorunuz
   `uri`/`password` gibi ayri anahtarlar uretiyorsa) `extraEnv` ile
   `valueFrom.secretKeyRef` kullanarak kendi DSN'inizi olusturmaniz
   gerekebilir - cogu OCP shop'u icin bu ASIL onerilen yoldur.

3. **SQLite (kucuk/tek kullanicili degerlendirme)** — `postgresql.enabled:
   false` + hicbir `extraEnv`/`extraEnvFrom` DB ayari vermeyin, imajin
   kendi varsayilanini (PVC uzerinde tek dosya) kullanir. Uygulama icinde
   Ayarlar ekranindan istediginiz zaman "Postgres'e tasi" sihirbaziyla
   (CLAUDE.md Bolum 7.10) veri kaybetmeden gecebilirsiniz.

**DIKKAT:** `postgresql.auth.password` **hex** olarak uretilmelidir
(`openssl rand -hex 24`), **base64 degil** — base64 alfabesindeki `/` `+`
`=` karakterleri `S3BT_DATABASE_URL` DSN'inin kendi ayiricilariyla
(`user:PAROLA@host`) catisip baglantiyi sessizce bozar. Chart bunu
render zamaninda tespit edip (`@` `/` `:` `#` `?` veya bosluk icin) acikca
hata verir, ama yine de dogru komutu kullanin.

## Sirlar (S3BT_MASTER_KEY / S3BT_JWT_SECRET)

Sirlar imaja **gomulmez**, sadece runtime ortam degiskeni olarak verilir.
Chart iki mod destekler:

1. **`secret.create: true`** (varsayilan) — chart, `secret.masterKey` ve
   `secret.jwtSecret` degerlerinden bir `Secret` olusturur. Bu iki alan
   **zorunludur**; bos birakilirsa render/install hata verir.
2. **`secret.create: false` + `secret.existingSecretName`** — sirlari
   onceden `kubectl create secret generic <ad> \
   --from-literal=S3BT_MASTER_KEY=... --from-literal=S3BT_JWT_SECRET=...`
   ile ya da bir sir yoneticisiyle (Sealed Secrets, Vault) olusturun; chart
   bu Secret'a sadece referans verir, olusturmaz/silmez.

**DIKKAT:** `S3BT_MASTER_KEY` ilk kurulumdan sonra **sabit** tutulmalidir.
Degisirse veritabaninda sifreli duran ortam credential'lari cozulemez hale
gelir. `helm upgrade` sirasinda `--set-string secret.masterKey=...` degerini
**her seferinde ayni** vermeniz gerekir (Helm degerleri kalici olarak
saklamaz) — ya `-f` ile bir values dosyasindan okuyun ya da
`secret.create: false` + harici bir Secret kullanin.

## Guncelleme / kaldirma

```bash
helm upgrade s3bridgetool s3bridgetool/s3bridgetool -n s3bridgetool -f <ayni-values>
helm uninstall s3bridgetool -n s3bridgetool   # PVC varsayilan olarak SILINMEZ (Helm PVC'leri otomatik silmez)
```

## Chart'i dogrulama (bu depoyu klonlayanlar icin)

```bash
helm lint .
helm template s3bridgetool . -f values-openshift.yaml \
  --set image.repository=x \
  --set-string secret.masterKey=x --set-string secret.jwtSecret=y \
  --set-string postgresql.auth.password="$(openssl rand -hex 24)"
```
