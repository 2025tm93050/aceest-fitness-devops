#!/usr/bin/env bash
# Run Jenkins LTS on this machine, fully configured as code (no setup wizard):
#   plugins from jenkins/plugins.txt; admin user, credentials, SonarQube server and the
#   pipeline job from jenkins/casc.yaml. Secrets are read from ~/.aceest-lab/secrets.env.
# Optional: export GHCR_TOKEN (a token with write:packages) so Jenkins can push images to GHCR.
set -euo pipefail

REPO_DIR="$(cd "$(dirname "$0")/../.." && pwd)"
LAB_DIR="${LAB_DIR:-$HOME/.aceest-lab}"
SECRETS="$LAB_DIR/secrets.env"
TOOLS="$LAB_DIR/jenkins-tools"
export JENKINS_HOME="$LAB_DIR/jenkins_home"

mkdir -p "$TOOLS" "$JENKINS_HOME"
touch "$SECRETS"
chmod 600 "$SECRETS"
ghcr_from_env="${GHCR_TOKEN:-}"
# shellcheck source=/dev/null
source "$SECRETS"

save() {
    { grep -v "^$1=" "$SECRETS" || true; echo "$1=$2"; } >"$SECRETS.tmp"
    mv "$SECRETS.tmp" "$SECRETS"
    chmod 600 "$SECRETS"
}

if [ -z "${SONAR_TOKEN:-}" ]; then
    echo "No SonarQube token yet - run scripts/lab/start-sonarqube.sh first" >&2
    exit 1
fi
if [ -z "${JENKINS_ADMIN_PASSWORD:-}" ]; then
    JENKINS_ADMIN_PASSWORD="$(openssl rand -base64 24 | tr -dc 'A-Za-z0-9' | head -c 20)"
    save JENKINS_ADMIN_PASSWORD "$JENKINS_ADMIN_PASSWORD"
fi
if [ -n "$ghcr_from_env" ]; then
    GHCR_TOKEN="$ghcr_from_env"
    save GHCR_TOKEN "$GHCR_TOKEN"
fi
GHCR_TOKEN="${GHCR_TOKEN:-none}"

if curl -fs -o /dev/null http://localhost:8080/login; then
    echo "Jenkins is already running at http://localhost:8080"
    exit 0
fi

# Jenkins LTS and the plugin installation manager
if [ ! -f "$TOOLS/jenkins.war" ]; then
    curl -fsSL -o "$TOOLS/jenkins.war" https://get.jenkins.io/war-stable/latest/jenkins.war
fi
if [ ! -f "$TOOLS/jenkins-plugin-manager.jar" ]; then
    url="$(curl -fsSL https://api.github.com/repos/jenkinsci/plugin-installation-manager-tool/releases/latest \
        | jq -r '.assets[] | select(.name | endswith(".jar")) | .browser_download_url' | head -n 1)"
    curl -fsSL -o "$TOOLS/jenkins-plugin-manager.jar" "$url"
fi
java -jar "$TOOLS/jenkins-plugin-manager.jar" --war "$TOOLS/jenkins.war" \
    --plugin-download-directory "$JENKINS_HOME/plugins" --plugin-file "$REPO_DIR/jenkins/plugins.txt"

export JENKINS_ADMIN_PASSWORD SONAR_TOKEN GHCR_TOKEN
export CASC_JENKINS_CONFIG="$REPO_DIR/jenkins/casc.yaml"
nohup java -Djenkins.install.runSetupWizard=false -jar "$TOOLS/jenkins.war" \
    --httpPort=8080 --enable-future-java >"$LAB_DIR/jenkins.log" 2>&1 &
echo $! >"$LAB_DIR/jenkins.pid"

echo "Waiting for Jenkins to start ..."
for _ in $(seq 1 60); do
    if curl -fs -o /dev/null http://localhost:8080/login; then
        echo "Jenkins ready at http://localhost:8080 (user admin, password in $SECRETS)"
        exit 0
    fi
    sleep 5
done
echo "Jenkins did not start - see $LAB_DIR/jenkins.log" >&2
exit 1
