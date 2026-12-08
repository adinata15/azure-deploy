# Reviewer endpoint checks

Open the [runtime architecture diagram](azure-hello-architecture.html) beside this guide. Each hop below matches a path on that diagram.

You need a browser and `curl`. You do not need Azure or GitHub.

In Windows PowerShell, `curl` is an alias for `Invoke-WebRequest`. Use `curl.exe` as written below.

A hop passes when the expected phrase appears in the body. Front Door hops also need the response header `X-Served-By: azure-front-door`. Use `curl.exe -sS` for the body and `curl.exe -sSI` for that header.

If the six origin URLs pass and Front Door does not, wait a few minutes and retry. Edge propagation can finish after the apply job.

**Snapshot date:** 2026-12-08 (from the latest successful Apply and smoke runs on that day).

---

## Expected bodies

| Hop | Expected body contains |
| --- | --- |
| Function App `/api/function` | `hello from function` |
| Function App `/api/health` | `ok` |
| API Management `/hello` | `hello from api gateway` |
| API Management `/function` | `hello from function` |
| Blob static website `/` | `hello from blob storage` |
| Load balancer `/` (HTTP) | `hello from virtual machine` |
| Front Door `/` | `hello from blob storage` |
| Front Door `/cdn` | `hello from cdn` |
| Front Door `/gateway` | `hello from api gateway` |
| Front Door `/function` | `hello from function` |

API Management `/hello` returns the gateway phrase itself. It does not call the function.

---

## Dev (`rg-azure-hello-dev`)

### 1. Function App `/api/function`

```bash
curl.exe -sS "https://func-azurehello-dev-89d44018.azurewebsites.net/api/function"
```

Expect: `hello from function`

### 2. Function App `/api/health`

```bash
curl.exe -sS "https://func-azurehello-dev-89d44018.azurewebsites.net/api/health"
```

Expect: `ok`

### 3. API Management `/hello`

```bash
curl.exe -sS "https://apim-azurehello-dev-89d44018.azure-api.net/hello"
```

Expect: `hello from api gateway`

### 4. API Management `/function`

```bash
curl.exe -sS "https://apim-azurehello-dev-89d44018.azure-api.net/function"
```

Expect: `hello from function`

### 5. Blob static website `/`

```bash
curl.exe -sS "https://stazureheldevw89d44018.z23.web.core.windows.net/"
```

Expect: body contains `hello from blob storage`

### 6. Load balancer `/` (HTTP)

```bash
curl.exe -sS "http://20.189.93.69/"
```

Expect: body contains `hello from virtual machine`

### 7. Front Door `/`

```bash
curl.exe -sS "https://afdazureheldev89d44018-chdudeg2g5e2bngs.z01.azurefd.net/"
curl.exe -sSI "https://afdazureheldev89d44018-chdudeg2g5e2bngs.z01.azurefd.net/"
```

Expect: body contains `hello from blob storage`; header `X-Served-By: azure-front-door`

### 8. Front Door `/cdn`

```bash
curl.exe -sS "https://afdazureheldev89d44018-chdudeg2g5e2bngs.z01.azurefd.net/cdn"
curl.exe -sSI "https://afdazureheldev89d44018-chdudeg2g5e2bngs.z01.azurefd.net/cdn"
```

Expect: `hello from cdn`; header `X-Served-By: azure-front-door`

### 9. Front Door `/gateway`

```bash
curl.exe -sS "https://afdazureheldev89d44018-chdudeg2g5e2bngs.z01.azurefd.net/gateway"
curl.exe -sSI "https://afdazureheldev89d44018-chdudeg2g5e2bngs.z01.azurefd.net/gateway"
```

Expect: `hello from api gateway`; header `X-Served-By: azure-front-door`

### 10. Front Door `/function`

```bash
curl.exe -sS "https://afdazureheldev89d44018-chdudeg2g5e2bngs.z01.azurefd.net/function"
curl.exe -sSI "https://afdazureheldev89d44018-chdudeg2g5e2bngs.z01.azurefd.net/function"
```

Expect: `hello from function`; header `X-Served-By: azure-front-door`

---

## UAT (`rg-azure-hello-uat`)

### 1. Function App `/api/function`

```bash
curl.exe -sS "https://func-azurehello-uat-89d44018.azurewebsites.net/api/function"
```

Expect: `hello from function`

### 2. Function App `/api/health`

```bash
curl.exe -sS "https://func-azurehello-uat-89d44018.azurewebsites.net/api/health"
```

Expect: `ok`

### 3. API Management `/hello`

```bash
curl.exe -sS "https://apim-azurehello-uat-89d44018.azure-api.net/hello"
```

Expect: `hello from api gateway`

### 4. API Management `/function`

```bash
curl.exe -sS "https://apim-azurehello-uat-89d44018.azure-api.net/function"
```

Expect: `hello from function`

### 5. Blob static website `/`

```bash
curl.exe -sS "https://stazureheluatw89d44018.z23.web.core.windows.net/"
```

Expect: body contains `hello from blob storage`

### 6. Load balancer `/` (HTTP)

```bash
curl.exe -sS "http://20.239.191.203/"
```

Expect: body contains `hello from virtual machine`

### 7. Front Door `/`

```bash
curl.exe -sS "https://afdazureheluat89d44018-fzgbevebgpc4hre0.z01.azurefd.net/"
curl.exe -sSI "https://afdazureheluat89d44018-fzgbevebgpc4hre0.z01.azurefd.net/"
```

Expect: body contains `hello from blob storage`; header `X-Served-By: azure-front-door`

### 8. Front Door `/cdn`

```bash
curl.exe -sS "https://afdazureheluat89d44018-fzgbevebgpc4hre0.z01.azurefd.net/cdn"
curl.exe -sSI "https://afdazureheluat89d44018-fzgbevebgpc4hre0.z01.azurefd.net/cdn"
```

Expect: `hello from cdn`; header `X-Served-By: azure-front-door`

### 9. Front Door `/gateway`

```bash
curl.exe -sS "https://afdazureheluat89d44018-fzgbevebgpc4hre0.z01.azurefd.net/gateway"
curl.exe -sSI "https://afdazureheluat89d44018-fzgbevebgpc4hre0.z01.azurefd.net/gateway"
```

Expect: `hello from api gateway`; header `X-Served-By: azure-front-door`

### 10. Front Door `/function`

```bash
curl.exe -sS "https://afdazureheluat89d44018-fzgbevebgpc4hre0.z01.azurefd.net/function"
curl.exe -sSI "https://afdazureheluat89d44018-fzgbevebgpc4hre0.z01.azurefd.net/function"
```

Expect: `hello from function`; header `X-Served-By: azure-front-door`

---

## Prod (`rg-azure-hello-prod`)

### 1. Function App `/api/function`

```bash
curl.exe -sS "https://func-azurehello-prod-89d44018.azurewebsites.net/api/function"
```

Expect: `hello from function`

### 2. Function App `/api/health`

```bash
curl.exe -sS "https://func-azurehello-prod-89d44018.azurewebsites.net/api/health"
```

Expect: `ok`

### 3. API Management `/hello`

```bash
curl.exe -sS "https://apim-azurehello-prod-89d44018.azure-api.net/hello"
```

Expect: `hello from api gateway`

### 4. API Management `/function`

```bash
curl.exe -sS "https://apim-azurehello-prod-89d44018.azure-api.net/function"
```

Expect: `hello from function`

### 5. Blob static website `/`

```bash
curl.exe -sS "https://stazurehelprodw89d44018.z23.web.core.windows.net/"
```

Expect: body contains `hello from blob storage`

### 6. Load balancer `/` (HTTP)

```bash
curl.exe -sS "http://20.196.196.131/"
```

Expect: body contains `hello from virtual machine`

### 7. Front Door `/`

```bash
curl.exe -sS "https://afdazurehelprod89d44018-axhgh5aaave3cac4.z01.azurefd.net/"
curl.exe -sSI "https://afdazurehelprod89d44018-axhgh5aaave3cac4.z01.azurefd.net/"
```

Expect: body contains `hello from blob storage`; header `X-Served-By: azure-front-door`

### 8. Front Door `/cdn`

```bash
curl.exe -sS "https://afdazurehelprod89d44018-axhgh5aaave3cac4.z01.azurefd.net/cdn"
curl.exe -sSI "https://afdazurehelprod89d44018-axhgh5aaave3cac4.z01.azurefd.net/cdn"
```

Expect: `hello from cdn`; header `X-Served-By: azure-front-door`

### 9. Front Door `/gateway`

```bash
curl.exe -sS "https://afdazurehelprod89d44018-axhgh5aaave3cac4.z01.azurefd.net/gateway"
curl.exe -sSI "https://afdazurehelprod89d44018-axhgh5aaave3cac4.z01.azurefd.net/gateway"
```

Expect: `hello from api gateway`; header `X-Served-By: azure-front-door`

### 10. Front Door `/function`

```bash
curl.exe -sS "https://afdazurehelprod89d44018-axhgh5aaave3cac4.z01.azurefd.net/function"
curl.exe -sSI "https://afdazurehelprod89d44018-axhgh5aaave3cac4.z01.azurefd.net/function"
```

Expect: `hello from function`; header `X-Served-By: azure-front-door`

---

## Maintainer: refresh after apply

Reviewers can stop above this line.

After the next apply for a stage, replace that stage’s URLs from Terraform:

```bash
cd infra
STAGE=dev   # or uat / prod
terraform output -json smoke_urls
```

Paste these keys into the matching section and update the snapshot date:

| Key | Hop in this guide |
| --- | --- |
| `function_direct` | Function App `/api/function` |
| `function_health` | Function App `/api/health` |
| `apim_hello` | API Management `/hello` |
| `apim_function` | API Management `/function` |
| `web_static` | Blob static website `/` |
| `lb_hello` | Load balancer `/` |
| `frontdoor_web` | Front Door `/` |
| `frontdoor_cdn` | Front Door `/cdn` |
| `frontdoor_gateway` | Front Door `/gateway` |
| `frontdoor_function` | Front Door `/function` |

You can also copy the same JSON from the Export outputs step in the Apply and smoke job log.
