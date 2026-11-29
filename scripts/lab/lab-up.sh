#!/usr/bin/env bash
# Bring the whole CI/CD lab up on a fresh or restarted Codespace / Linux VM:
# Kubernetes (Minikube), SonarQube, Jenkins and every deployment strategy behind the gateway.
set -euo pipefail
cd "$(dirname "$0")/../.."

scripts/lab/start-minikube.sh
scripts/lab/start-sonarqube.sh
scripts/lab/start-jenkins.sh
k8s/scripts/deploy-all.sh

cat <<'EOF'

Lab is up:
  Jenkins    http://localhost:8080   (user admin, password in ~/.aceest-lab/secrets.env)
  SonarQube  http://localhost:9000   (user admin, password in ~/.aceest-lab/secrets.env)
  Gateway    http://localhost:30080  (all deployment strategies)
In a Codespace, make the gateway public with:
  gh codespace ports visibility 30080:public -c <codespace-name>
EOF
