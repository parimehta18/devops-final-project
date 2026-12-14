# DevOps Final Project

Spring Boot + MySQL app deployed on Minikube, with Jenkins and Nexus.
GitHub repo: <PUT YOUR PUBLIC REPO URL HERE>

## Prerequisites
Docker, Minikube, kubectl, Java 17 (optional, only for local runs), Git.

## One-command deploy
    chmod +x deploy.sh && ./deploy.sh

## Images
- `webapp:1` (built in Minikube from `Dockerfile`), `mysql:8.0`, `jenkins/jenkins:lts`, `sonatype/nexus3`

## Apply / verify commands per file
| File | Apply | Verify |
|---|---|---|
| mysql-configmap.yaml | `kubectl apply -f mysql-configmap.yaml` | `kubectl get configmap mysql-config -o yaml` |
| pv.yaml | `kubectl apply -f pv.yaml` | `kubectl get pv` |
| pvc.yaml | `kubectl apply -f pvc.yaml` | `kubectl get pvc` (STATUS Bound) |
| mysql-deployment.yaml | `kubectl apply -f mysql-deployment.yaml` | `kubectl get pods`, `kubectl logs deploy/mysql` |
| jenkins-deployment.yaml | `kubectl apply -f jenkins-deployment.yaml` | `kubectl get pods`, `minikube service jenkins --url` |
| nexus-deployment.yaml | `kubectl apply -f nexus-deployment.yaml` | `kubectl get pods`, `minikube service nexus --url` |
| webapp-deployment.yaml | `kubectl apply -f webapp-deployment.yaml` | `kubectl get pods`, `kubectl logs deploy/webapp` |
| service.yaml | `kubectl apply -f service.yaml` | `kubectl get svc`, `minikube service webapp-service --url` |

## Test the app
    curl $(minikube service webapp-service --url)/
    curl -X POST $(minikube service webapp-service --url)/api/messages -H 'Content-Type: application/json' -d '{"content":"hi"}'
    curl $(minikube service webapp-service --url)/api/messages
    kubectl exec deploy/mysql -- sh -c 'mysql -u$MYSQL_USER -p$MYSQL_PASSWORD $MYSQL_DATABASE -e "SELECT * FROM messages;"'

## Jenkins / Nexus setup
- Jenkins initial password: `kubectl exec deploy/jenkins -- cat /var/jenkins_home/secrets/initialAdminPassword`
- Nexus initial password: `kubectl exec deploy/nexus -- cat /nexus-data/admin.password`
- Nexus: use the default `maven-snapshots` / `maven-releases` repos (set snapshot repo Deployment policy to allow).
- Jenkins: install suggested plugins; Manage Jenkins > Tools > add Maven named `maven-3`;
  add credentials ID `nexus-credentials` (Nexus admin user/pass); create a Pipeline job from SCM using your GitHub repo.
