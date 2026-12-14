#!/usr/bin/env bash
# Checks manifests, starts Minikube, builds/loads the webapp image, deploys everything,
# waits for each rollout and finishes with automatic smoke tests (no manual steps).
set -euo pipefail
cd "$(dirname "$0")"

say()  { echo; echo "==> $*"; }
fail() { echo "FAILED: $*" >&2; exit 1; }

say "Checking required files"
REQUIRED=(mysql-configmap.yaml pv.yaml pvc.yaml mysql-deployment.yaml service.yaml \
          jenkins-deployment.yaml nexus-deployment.yaml webapp-deployment.yaml Dockerfile)
for f in "${REQUIRED[@]}"; do
  [ -f "$f" ] && echo "  ok  $f" || fail "missing $f"
done

say "Manifests in this project"
echo "  ConfigMaps : $(grep -l '^kind: ConfigMap'  *.yaml | tr '\n' ' ')"
echo "  Deployments: $(grep -l '^kind: Deployment' *.yaml | tr '\n' ' ')"
echo "  Services   : $(grep -l '^kind: Service'    *.yaml | tr '\n' ' ')"
echo "  Volumes    : $(grep -lE '^kind: Persistent' *.yaml | tr '\n' ' ')"

say "Starting Minikube (if needed)"
if minikube status >/dev/null 2>&1; then
  echo "  Minikube already running"
else
  minikube start --memory=4096 --cpus=2 || minikube start
fi
kubectl config use-context minikube >/dev/null
kubectl wait --for=condition=Ready node/minikube --timeout=180s

say "Preparing hostPath for the PersistentVolume"
minikube ssh "sudo mkdir -p /data/mysql-pv && sudo chmod 777 /data/mysql-pv"

say "Building webapp image (VM Docker build, then load into Minikube)"
if minikube image ls 2>/dev/null | grep -q 'webapp:1'; then
  echo "  webapp:1 already loaded"
else
  docker build -t webapp:1 .
  minikube image load webapp:1
fi

say "Applying manifests (dependency order)"
kubectl apply -f mysql-configmap.yaml
kubectl apply -f pv.yaml
kubectl apply -f pvc.yaml
kubectl apply -f service.yaml
kubectl apply -f mysql-deployment.yaml
kubectl rollout status deployment/mysql --timeout=600s
kubectl apply -f webapp-deployment.yaml
kubectl rollout status deployment/webapp --timeout=600s
kubectl apply -f jenkins-deployment.yaml
kubectl apply -f nexus-deployment.yaml
kubectl rollout status deployment/jenkins --timeout=600s
kubectl rollout status deployment/nexus   --timeout=900s

say "Smoke tests"
kubectl port-forward svc/webapp-service 18080:8080 >/dev/null 2>&1 &
PF=$!
trap 'kill $PF 2>/dev/null || true' EXIT
for i in $(seq 1 30); do curl -fsS http://localhost:18080/ >/dev/null 2>&1 && break; sleep 2; done
echo -n "  GET /            : "; curl -fsS http://localhost:18080/ || fail "webapp not answering"; echo
STAMP="deploy-$(date +%s)"
echo -n "  POST /api/messages: "
curl -fsS -X POST http://localhost:18080/api/messages -H 'Content-Type: application/json' \
     -d "{\"content\":\"$STAMP\"}"; echo
echo -n "  GET /api/messages : "; curl -fsS http://localhost:18080/api/messages; echo
echo "  Row in MySQL:"
kubectl exec deploy/mysql -- sh -c \
  "mysql -u\$MYSQL_USER -p\$MYSQL_PASSWORD \$MYSQL_DATABASE -e \"SELECT * FROM messages WHERE content='$STAMP';\"" 2>/dev/null \
  | grep -q "$STAMP" && echo "  PASS: record found in MySQL" || fail "record not found in MySQL"
[ "$(kubectl get pvc mysql-pvc -o jsonpath='{.status.phase}')" = "Bound" ] \
  && echo "  PASS: mysql-pvc is Bound" || fail "PVC not bound"

say "Final status"
kubectl get configmap mysql-config
kubectl get pv,pvc
kubectl get deployments,pods
kubectl get svc
echo
echo "Webapp  : $(minikube ip):32000   (or: minikube service webapp-service --url)"
echo "Jenkins : $(minikube ip):32080"
echo "Nexus   : $(minikube ip):32081"
echo; echo "ALL CHECKS PASSED"
