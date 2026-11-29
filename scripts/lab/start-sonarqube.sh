#!/usr/bin/env bash
# Start SonarQube (Community Build, Docker) and configure it for this project:
# new admin password, project "aceest-fitness", quality gate "ACEest Gate" and an analysis token for Jenkins.
# Secrets go to ~/.aceest-lab/secrets.env (chmod 600) and are never printed.
set -euo pipefail

LAB_DIR="${LAB_DIR:-$HOME/.aceest-lab}"
SECRETS="$LAB_DIR/secrets.env"
SONAR_URL="${SONAR_URL:-http://localhost:9000}"
PROJECT_KEY="aceest-fitness"
GATE="ACEest Gate"

mkdir -p "$LAB_DIR"
touch "$SECRETS"
chmod 600 "$SECRETS"
# shellcheck source=/dev/null
source "$SECRETS"

save() {
    { grep -v "^$1=" "$SECRETS" || true; echo "$1=$2"; } >"$SECRETS.tmp"
    mv "$SECRETS.tmp" "$SECRETS"
    chmod 600 "$SECRETS"
}

if ! docker ps --format '{{.Names}}' | grep -qx sonarqube; then
    docker start sonarqube 2>/dev/null || docker run -d --name sonarqube --restart unless-stopped \
        -p 9000:9000 -e SONAR_ES_BOOTSTRAP_CHECKS_DISABLE=true \
        -v sonarqube_data:/opt/sonarqube/data \
        -v sonarqube_extensions:/opt/sonarqube/extensions \
        -v sonarqube_logs:/opt/sonarqube/logs \
        sonarqube:community
fi

echo "Waiting for SonarQube to be UP ..."
until [ "$(curl -s "$SONAR_URL/api/system/status" | jq -r '.status' 2>/dev/null)" = "UP" ]; do
    sleep 5
done

# 1. Replace the default admin/admin password (only once)
if [ -z "${SONAR_ADMIN_PASSWORD:-}" ]; then
    SONAR_ADMIN_PASSWORD="Aceest-9$(openssl rand -hex 8)!"
    curl -fsS -u admin:admin -X POST "$SONAR_URL/api/users/change_password" \
        --data-urlencode login=admin --data-urlencode previousPassword=admin \
        --data-urlencode "password=$SONAR_ADMIN_PASSWORD"
    save SONAR_ADMIN_PASSWORD "$SONAR_ADMIN_PASSWORD"
fi

api() { curl -fsS -u "admin:$SONAR_ADMIN_PASSWORD" "$@"; }

# 2. Project
if ! api --get "$SONAR_URL/api/projects/search" --data-urlencode "projects=$PROJECT_KEY" \
    | jq -e '.components | length > 0' >/dev/null; then
    api -X POST "$SONAR_URL/api/projects/create" \
        --data-urlencode "project=$PROJECT_KEY" --data-urlencode "name=ACEest Fitness & Gym" >/dev/null
fi

# 3. Quality gate on the whole code base (the build fails if any condition is not met)
condition() {
    # Newer SonarQube versions name the rating metrics software_quality_*; try the given names in order.
    local op="$1" error="$2" metric
    shift 2
    for metric in "$@"; do
        if api -X POST "$SONAR_URL/api/qualitygates/create_condition" --data-urlencode "gateName=$GATE" \
            --data-urlencode "metric=$metric" --data-urlencode "op=$op" --data-urlencode "error=$error" \
            >/dev/null 2>&1; then
            echo "  condition: $metric $op $error"
            return 0
        fi
    done
    echo "  could not add condition for $*" >&2
}

if ! api --get "$SONAR_URL/api/qualitygates/show" --data-urlencode "name=$GATE" >/dev/null 2>&1; then
    echo "Creating quality gate '$GATE'"
    api -X POST "$SONAR_URL/api/qualitygates/create" --data-urlencode "name=$GATE" >/dev/null
    condition LT 90 coverage
    condition GT 3 duplicated_lines_density
    condition GT 1 software_quality_reliability_rating reliability_rating
    condition GT 1 software_quality_security_rating security_rating
    condition GT 1 software_quality_maintainability_rating sqale_rating
fi
api -X POST "$SONAR_URL/api/qualitygates/select" \
    --data-urlencode "gateName=$GATE" --data-urlencode "projectKey=$PROJECT_KEY"

# 4. Analysis token for Jenkins
if [ -z "${SONAR_TOKEN:-}" ]; then
    SONAR_TOKEN="$(api -X POST "$SONAR_URL/api/user_tokens/generate" \
        --data-urlencode "name=jenkins-$(date +%s)" --data-urlencode "type=PROJECT_ANALYSIS_TOKEN" \
        --data-urlencode "projectKey=$PROJECT_KEY" | jq -r '.token')"
    save SONAR_TOKEN "$SONAR_TOKEN"
fi

echo "SonarQube ready: $SONAR_URL  project=$PROJECT_KEY  gate='$GATE'  (credentials in $SECRETS)"
