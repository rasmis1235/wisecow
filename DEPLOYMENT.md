# Wisecow deployment

## Files
- `Dockerfile` - ubuntu image with fortune, cowsay and netcat, runs as non root user
- `k8s/` - namespace, deployment (2 replicas), service, ingress with tls, cert-manager issuers
- `.github/workflows/ci-cd.yaml` - builds and pushes image to ghcr on every push to main, then deploys
- `scripts/` - system health monitor (bash) and app health checker (python)
- `docs/Wisecow_Test_Cases.xlsx` - test cases and results

## Run with docker
```
docker build -t wisecow .
docker run -p 4499:4499 wisecow
```
Open http://localhost:4499

## Deploy on minikube
```
minikube start
minikube addons enable ingress
kubectl apply -f https://github.com/cert-manager/cert-manager/releases/download/v1.16.2/cert-manager.yaml

kubectl apply -f k8s/namespace.yaml -f k8s/deployment.yaml -f k8s/service.yaml
kubectl apply -f k8s/tls-issuer.yaml -f k8s/ingress.yaml
kubectl -n wisecow get pods,svc,ingress,certificate
```

Test http:
```
kubectl -n wisecow port-forward svc/wisecow 8080:80
curl http://localhost:8080
```

Test https through ingress:
```
kubectl -n ingress-nginx port-forward svc/ingress-nginx-controller 8443:443 8081:80
curl -k --resolve wisecow.local:8443:127.0.0.1 https://wisecow.local:8443
curl -I --resolve wisecow.local:8081:127.0.0.1 http://wisecow.local:8081
```
Second one should give 308 redirect to https.

## CI/CD
- Push to main builds the image, tags it `latest` and with the commit sha, pushes to ghcr and runs a quick test on it.
- Deploy job needs a `KUBE_CONFIG` secret (base64 kubeconfig). If it is not set the job just skips.

## TLS
cert-manager creates the cert in secret `wisecow-tls`. Selfsigned issuer for local, change the ingress annotation to `letsencrypt-prod` for a real domain.

## Testing
Tested on minikube 1.39:
- pods come up, service works, deleted pods come back
- cert is issued, https works, http redirects to https
- rolling update to the sha tagged image works with no downtime
- deploy job commands tested on local cluster (github runner can't reach a local cluster)

Details in `docs/Wisecow_Test_Cases.xlsx` (24 pass, 1 fail, 2 not run).

## Known issue
wisecow.sh handles one connection at a time with nc and restarts nc after each reply. If a request comes in that gap it gets refused. Got 1 fail in 50 requests. Running 2 replicas helps, proper fix would be something like `socat TCP-LISTEN:4499,fork`.
