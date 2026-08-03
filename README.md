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
bkz. asagidaki "Sirlar" bolumu):

```bash
MASTER_KEY="$(openssl rand -base64 32)"
JWT_SECRET="$(openssl rand -base64 32)"
```

### OpenShift

```bash
helm install s3bridgetool s3bridgetool/s3bridgetool \
  -n s3bridgetool --create-namespace \
  -f values-openshift.yaml \
  --set image.repository=<DEĞİŞTİR-registry-adresi> \
  --set image.tag=<DEĞİŞTİR-imaj-etiketi> \
  --set route.host=<DEĞİŞTİR-alan-adi> \
  --set-string secret.masterKey="$MASTER_KEY" \
  --set-string secret.jwtSecret="$JWT_SECRET"
```

### Duz Kubernetes

```bash
helm install s3bridgetool s3bridgetool/s3bridgetool \
  -n s3bridgetool --create-namespace \
  -f values-kubernetes.yaml \
  --set image.repository=<DEĞİŞTİR-registry-adresi> \
  --set image.tag=<DEĞİŞTİR-imaj-etiketi> \
  --set ingress.host=<DEĞİŞTİR-alan-adi> \
  --set-string secret.masterKey="$MASTER_KEY" \
  --set-string secret.jwtSecret="$JWT_SECRET"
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
  --set-string secret.jwtSecret="$JWT_SECRET"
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
| `persistence.enabled` | `true` | Uygulamanin SQLite DB + katalog + job log'lari icin tek PVC. |
| `persistence.size` | `10Gi` | **DEĞİŞTİR** — beklenen veri hacmine gore. |
| `persistence.storageClassName` | `""` (kume varsayilani) | AKS: `managed-csi`, OCP/ODF: `ocs-storagecluster-ceph-rbd` gibi. |
| `persistence.existingClaim` | `""` | Doluysa chart PVC olusturmaz, mevcut PVC'yi kullanir. |
| `secret.create` | `true` | `false` ise `secret.existingSecretName` zorunludur. |
| `secret.masterKey` / `secret.jwtSecret` | `""` | **DEĞİŞTİR — zorunlu.** `openssl rand -base64 32`. Bos birakilirsa `helm install/upgrade` **hata verir** (guvensiz varsayilan sir olusturulmaz). |
| `secret.existingSecretName` | `""` | Sirlari harici yonetiyorsaniz (Sealed Secrets, Vault) mevcut Secret adi. |
| `extraEnv` / `extraEnvFrom` | `[]` | Ek ortam degiskenleri (orn. harici PostgreSQL DSN). |
| `resources` | `250m/256Mi` istek, `1/1Gi` limit | **DEĞİŞTİR** — yuk profilinize gore. |
| `podSecurityContext` / `containerSecurityContext` | nonroot, read-only rootfs, `RuntimeDefault` seccomp | Uygulama imaji sabit UID 10001/GID 0 ile calisir; degistirmeniz gerekmez. |
| `nodeSelector` / `tolerations` / `affinity` | `{}` / `[]` / `{}` | |

`replicaCount` **bilerek values'ta yok** — Deployment icinde `1` olarak
sabitlenmistir. Varsayilan veritabani SQLite oldugu icin birden fazla pod
ayni dosyaya yazip veri bozulmasina yol acabilir. Coklu pod icin once
uygulama tarafinda PostgreSQL'e gecin.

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
  --set-string secret.masterKey=x --set-string secret.jwtSecret=y
```
