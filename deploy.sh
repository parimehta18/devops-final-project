#!/usr/bin/env bash
# Task 10: check manifests, start Minikube, deploy everything
set -euo pipefail
cd "$(dirname "$0")"

FILES=(mysql-configmap.yaml pv.yaml pvc.yaml mysql-deployment.yaml service.yaml
       jenkins-deployment.yaml nexus-deployment.yaml webapp-deployment.yaml)

echo "==> Checking required files"
for f in "${FILES[@]}" Dockerfile; do
  [[ -f "$f" ]] || { echo "MISSING: $f"; exit 1; }
  echo "  ok  $f"
done
echo "==> Manifests in this project:"
echo "  ConfigMaps : $(grep -l 'kind: ConfigMap' *.yaml | tr '\n' ' ')"
echo "  Deployments: $(grep -l 'kind: Deployment' *.yaml | tr '\n' ' ')"
echo "  Services   : $(grep -l 'kind: Service' *.yaml | tr '\n' ' ')"

echo "==> Starting Minikube (if needed)"
if ! minikube status >/dev/null 2>&1; then
  minikube start --memory=4096 --cpus=2
else
  echo "  Minikube already running"
fi
kubectl config use-context minikube

echo "==> Building webapp image inside Minikube"
minikube image build -t webapp:1 .

echo "==> Applying manifests (dependency order)"
kubectl apply -f mysql-configmap.yaml
kubectl apply -f pv.yaml
kubectl apply -f pvc.yaml
kubectl apply -f service.yaml
kubectl apply -f mysql-deployment.yaml
kubectl rollout status deployment/mysql --timeout=300s
kubectl apply -f jenkins-deployment.yaml
kubectl apply -f nexus-deployment.yaml
kubectl apply -f webapp-deployment.yaml

echo "==> Waiting for rollouts"
for d in jenkins nexus webapp; do
  kubectl rollout status deployment/$d --timeout=400s
done

echo "==> Final status"
kubectl get configmap,pv,pvc,deployments,pods,svc
echo
echo "Webapp : $(minikube service webapp-service --url)"
echo "Jenkins: $(minikube service jenkins --url)"
echo "Nexus  : $(minikube service nexus --url | head -1)"
