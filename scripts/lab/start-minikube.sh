#!/usr/bin/env bash
# Start the local Kubernetes cluster (Minikube, Docker driver).
# --ports publishes the gateway NodePort 30080 on this machine, so http://localhost:30080 reaches it.
set -euo pipefail

if minikube status --format '{{.Host}}' 2>/dev/null | grep -q Running; then
    echo "Minikube is already running"
else
    minikube start --driver=docker --cpus="${MINIKUBE_CPUS:-3}" --memory="${MINIKUBE_MEMORY:-6g}" \
        --ports=30080:30080
fi
kubectl get nodes -o wide
