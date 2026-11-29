# ACEest Fitness & Gym – DevOps CI/CD

[![CI/CD Pipeline](https://github.com/2025tm93050/aceest-fitness-devops/actions/workflows/main.yml/badge.svg?branch=main)](https://github.com/2025tm93050/aceest-fitness-devops/actions/workflows/main.yml)
[![Publish image to GHCR](https://github.com/2025tm93050/aceest-fitness-devops/actions/workflows/publish.yml/badge.svg)](https://github.com/2025tm93050/aceest-fitness-devops/actions/workflows/publish.yml)
![Python 3.12](https://img.shields.io/badge/python-3.12-3776AB?logo=python&logoColor=white)
![Flask 3.1](https://img.shields.io/badge/flask-3.1-000000?logo=flask)
![Docker](https://img.shields.io/badge/docker-multi--stage-2496ED?logo=docker&logoColor=white)
![Kubernetes](https://img.shields.io/badge/kubernetes-minikube-326CE5?logo=kubernetes&logoColor=white)
![SonarQube](https://img.shields.io/badge/sonarqube-quality%20gate%20passed-4E9BCD?logo=sonarqube&logoColor=white)

A Flask REST API that ACEest Fitness & Gym uses to manage clients, training programs, workouts, weekly progress and body metrics, delivered by a complete CI/CD pipeline:

**Git & GitHub** → **Pytest** → **SonarQube quality gate** → **Docker** → **GitHub Container Registry** → **Jenkins** (CI + CD) → **Kubernetes** with rolling update, blue-green, canary, A/B testing and shadow deployments, each with a rollback.

The business rules come from the original ACEest desktop (Tkinter) application, versions 1.0 to 3.2.4. Those files are kept in [`legacy/`](legacy/) (each version tagged `legacy-v*`), and the rules were rebuilt as a tested web service released as `v1.0.0`, `v1.1.0` and `v1.2.0`.

## Live deployment

All strategies run behind one gateway on the Minikube cluster:

**<https://aceest-devops-lab-jr5975jvwx77cp599-30080.app.github.dev/>**

| Path | Strategy | Try |
|---|---|---|
| `/` | Status page: which release answers on each path | [open](https://aceest-devops-lab-jr5975jvwx77cp599-30080.app.github.dev/) |
| `/rolling/` | Rolling update (Jenkins deploys every green build) | [`/rolling/version`](https://aceest-devops-lab-jr5975jvwx77cp599-30080.app.github.dev/rolling/version) |
| `/blue-green/` and `/blue-green-preview/` | Blue-green: live colour and idle colour | [`/blue-green/version`](https://aceest-devops-lab-jr5975jvwx77cp599-30080.app.github.dev/blue-green/version) |
| `/canary/` | Canary: about 20 % of requests reach the new release | [`/canary/version`](https://aceest-devops-lab-jr5975jvwx77cp599-30080.app.github.dev/canary/version) |
| `/ab/` | A/B testing: users split 50/50 and kept on their variant | [`/ab/version`](https://aceest-devops-lab-jr5975jvwx77cp599-30080.app.github.dev/ab/version) |
| `/shadow/` | Shadow: live answers, the new release gets a mirrored copy | [`/shadow/version`](https://aceest-devops-lab-jr5975jvwx77cp599-30080.app.github.dev/shadow/version) |

Any API path works behind a strategy prefix, for example `/rolling/programs` or `/canary/clients`.

> The cluster runs in a GitHub Codespace, so the URL answers while that Codespace is running (it stops after a period of inactivity; `scripts/lab/lab-up.sh` brings the whole lab back). On the first visit a browser shows GitHub's *"You are about to access a development port"* notice: click **Continue**. `curl` and API clients get the answer directly.

## Contents

- [Live deployment](#live-deployment)
- [Project structure](#project-structure)
- [Run locally](#run-locally)
- [API reference](#api-reference)
- [Run the tests](#run-the-tests)
- [Docker and the container registry](#docker-and-the-container-registry)
- [CI/CD architecture](#cicd-architecture)
- [Kubernetes deployment strategies](#kubernetes-deployment-strategies)
- [SonarQube quality gate](#sonarqube-quality-gate)
- [The lab: Jenkins, SonarQube and Minikube](#the-lab-jenkins-sonarqube-and-minikube)
- [Versions and Git workflow](#versions-and-git-workflow)
- [Evidence (Assignment 2)](#evidence-assignment-2)
- [Evidence (Assignment 1)](#evidence-assignment-1)

## Project structure

```text
aceest-fitness-devops/
├── ACEest_Fitness.py             # Entry point (gunicorn "ACEest_Fitness:app" / python ACEest_Fitness.py)
├── app.py                        # Flask application: REST API + SQLite storage
├── fitness.py                    # Business rules: programs, calories, BMI, membership, progress (pure functions)
├── requirements.txt              # Runtime dependencies (pinned)
├── requirements-dev.txt          # Runtime + test/lint tools (pytest, pytest-cov, flake8)
├── tests/                        # 132 Pytest tests (API, business rules, entry point)
├── Dockerfile                    # Multi-stage build: "test" image and slim, non-root "production" image
├── Jenkinsfile                   # Jenkins CI/CD pipeline: lint → tests → SonarQube → image → K8s deploy
├── sonar-project.properties      # SonarQube project settings (sources, tests, coverage report)
├── .github/workflows/main.yml    # GitHub Actions CI on every push / pull request
├── .github/workflows/publish.yml # Release workflow: tag vX.Y.Z → test → push image to GHCR
├── k8s/                          # Kubernetes manifests: one folder per deployment strategy + gateway
│   └── scripts/                  # Deploy, switch, promote, roll back and traffic-check scripts
├── jenkins/                      # Jenkins configured as code (casc.yaml) and its plugin list
├── scripts/lab/                  # Start Minikube, SonarQube and Jenkins in a Codespace / Linux VM
├── docs/evidence/                # Assignment 2 evidence (see below)
├── docs/screenshots/             # Assignment 1 evidence
└── legacy/                       # Original desktop app versions 1.0 – 3.2.4 (history only)
```

## Run locally

**Prerequisites:** Python 3.12 and Git.

```bash
git clone https://github.com/2025tm93050/aceest-fitness-devops.git
cd aceest-fitness-devops

python -m venv .venv
# Windows (PowerShell):   .venv\Scripts\Activate.ps1   (if blocked: Set-ExecutionPolicy -Scope Process Bypass)
# Linux / macOS:          source .venv/bin/activate

pip install -r requirements-dev.txt
python ACEest_Fitness.py
```

The API now runs at <http://localhost:5000>:

```bash
curl http://localhost:5000/health
# {"status":"ok","version":"1.2.0"}
curl http://localhost:5000/version
# {"app":"ACEest Fitness & Gym","pod":"<host name>","track":"stable","version":"1.2.0"}
```

> On Windows PowerShell 5.1, `curl` is an alias for `Invoke-WebRequest`. Use `curl.exe` or `Invoke-RestMethod http://localhost:5000/health` instead.

### Configuration

| Environment variable | Default | Purpose |
|---|---|---|
| `ACEEST_DB` | `aceest_fitness.db` | Path of the SQLite database file (created automatically) |
| `ACEEST_ADMIN_PASSWORD` | `admin` | Password of the built-in `admin` user, set when the database is first created |
| `APP_TRACK` | `stable` | Deployment track reported by `/version` and the `X-App-Track` header (blue, green, canary, …) |
| `PORT` | `5000` | Port used by `python ACEest_Fitness.py` |

## API reference

All requests and responses are JSON. Invalid input returns `400` with `{"error": "..."}`. A missing client returns `404`, a duplicate client name returns `409`, and a failed login returns `401`. Every response carries `X-App-Version` and `X-App-Track` headers.

| Method | Endpoint | Description |
|---|---|---|
| `GET` | `/` | App name, version and list of endpoints |
| `GET` | `/health` | Health check (also checks the database connection) |
| `GET` | `/version` | Version, deployment track and the pod that answered (since 1.1.0) |
| `POST` | `/login` | Verify `username` / `password`, returns the user's role |
| `GET` | `/programs` | All programs: `FL` Fat Loss, `MG` Muscle Gain, `BG` Beginner |
| `GET` | `/programs/<code>` | Program details: weekly workout plan, diet plan, calorie factor |
| `GET` `POST` | `/clients` | List clients / create a client (daily calories = weight × program factor) |
| `GET` `PUT` `DELETE` | `/clients/<id>` | Get, partially update or delete a client |
| `GET` | `/clients/<id>/summary` | One report: program, calories, BMI, membership, adherence (on track or not), workout totals, weight progress (since 1.2.0) |
| `GET` | `/clients/<id>/bmi` | BMI, category (Underweight / Normal / Overweight / Obese) and risk note |
| `POST` | `/clients/<id>/program` | Generate a training template for the client's (or a given) program |
| `GET` | `/clients/<id>/membership` | Membership status (`Active` / `Expired` / `None`) and renewal date |
| `GET` `POST` | `/clients/<id>/progress` | Weekly adherence entries (0–100 %) and the average |
| `GET` `POST` | `/clients/<id>/workouts` | Workouts (`Strength`, `Hypertrophy`, `Cardio`, `Mobility`) with exercises |
| `GET` `POST` | `/clients/<id>/metrics` | Body metrics: weight, waist, body fat |

**Example session** (bash or Git Bash):

```bash
curl -s -X POST http://localhost:5000/clients -H "Content-Type: application/json" \
     -d '{"name": "Arun", "age": 28, "height": 175, "weight": 80, "program": "FL", "membership_end": "2026-12-31"}'
# 201 Created: {"calories": 1760, "id": 1, "membership_status": "Active", "name": "Arun", ...}

curl -s -X POST http://localhost:5000/clients/1/progress -H "Content-Type: application/json" \
     -d '{"week": "Week 1", "adherence": 85}'
curl -s http://localhost:5000/clients/1/summary
```

## Run the tests

```bash
pytest                                                                        # all 132 tests
pytest -v --cov=ACEest_Fitness --cov=app --cov=fitness --cov-report=term-missing  # coverage (~99 %)
flake8 .                                                                      # lint / style check
```

Every test gets its own temporary SQLite database (`tests/conftest.py`), so tests never touch real data and can run in any order. The same suite runs on the developer machine, in GitHub Actions, in Jenkins, and **inside the Docker test image** in both pipelines. Coverage below 90 % fails the build.

## Docker and the container registry

```bash
docker pull ghcr.io/2025tm93050/aceest-fitness:1.2.0        # public, no login needed
docker run -d --name aceest -p 5000:5000 ghcr.io/2025tm93050/aceest-fitness:1.2.0

docker build --target test -t aceest-fitness:test . && docker run --rm aceest-fitness:test   # tests in a container
```

Every release is in **GitHub Container Registry**: [`ghcr.io/2025tm93050/aceest-fitness`](https://github.com/2025tm93050/aceest-fitness-devops/pkgs/container/aceest-fitness)

| Tags | Release | Built from |
|---|---|---|
| `1.2.0`, `1.2`, `latest` | Client summary report | tag `v1.2.0` |
| `1.1.0`, `1.1` | `/version` endpoint, version headers, `ACEest_Fitness.py` | tag `v1.1.0` |
| `1.0.0`, `1.0` | First web release | tag `v1.0.0` |

Release images are pushed by [`publish.yml`](.github/workflows/publish.yml): pushing a `vX.Y.Z` tag checks out that tag, runs the test suite inside the test image, and pushes the production image with the `X.Y.Z` and `X.Y` tags (plus `latest` for the newest release), using the repository's `GITHUB_TOKEN`. Images are labelled with their version, commit and source (OCI labels). Jenkins builds are tagged `X.Y.Z-build.N`.

How the Dockerfile is optimised for **size and security**:

| Technique | Why |
|---|---|
| `python:3.12-slim` base, multi-stage build | Test tools and test code never reach the production image |
| `requirements.txt` copied before the code | Dependency layer stays cached until the requirements change |
| `PIP_NO_CACHE_DIR`, `PYTHONDONTWRITEBYTECODE` | No pip cache or `.pyc` files left in the image |
| Non-root user `app` (uid 999), files read-only | The app cannot modify its own code or system files if compromised |
| `.dockerignore` | Keeps `.git`, virtualenvs, local databases, reports, docs and K8s files out of the build context |
| `HEALTHCHECK` on `/health`, `gunicorn` with 2 workers | Production WSGI server that Docker and Kubernetes can health-check |

## CI/CD architecture

```mermaid
flowchart LR
    dev([Developer]) -->|branch + pull request| repo[(GitHub repository)]
    repo -->|every push and PR| ga["GitHub Actions main.yml<br/>lint · K8s manifest + script validation<br/>image build · Pytest in container"]
    repo -->|tag vX.Y.Z| pub["publish.yml<br/>Pytest in container · push release image"]
    pub --> ghcr[("GHCR<br/>aceest-fitness:1.0.0 · 1.1.0 · 1.2.0")]
    repo -->|SCM polling every 2 min| jk
    subgraph jk ["Jenkins pipeline (Jenkinsfile)"]
        direction LR
        j1[Lint] --> j2["Unit tests<br/>coverage ≥ 90 %"] --> j3[SonarQube<br/>quality gate] --> j4[Build artifact] --> j5[Docker image] --> j6[Pytest in<br/>container] --> j7[Push / load image] --> j8[Rolling update] --> j9[Smoke test]
    end
    j3 <--> sq[(SonarQube)]
    j8 -->|auto rollback on failure| k8s
    ghcr -->|release images| k8s
    subgraph k8s ["Minikube: namespace aceest"]
        gw["nginx gateway<br/>NodePort 30080"] --> s1[rolling] & s2[blue-green] & s3[canary] & s4[A/B] & s5[shadow]
    end
```

**GitHub Actions** (`main.yml`) gives fast feedback on every push and pull request on GitHub's runners: Build & Lint, *Validate Kubernetes manifests & scripts* (`kubeconform -strict` and `shellcheck`), Docker Image Assembly (production image started and health-checked) and Automated Testing (Pytest inside the test image). Pull requests are merged only when it is green.

**Jenkins** runs the full pipeline from the `main` branch on the lab and is the delivery pipeline. A local Jenkins cannot receive GitHub webhooks, so it polls GitHub every 2 minutes (`pollSCM('H/2 * * * *')`) and every new commit starts a build:

| Stage | What it does | The build stops when |
|---|---|---|
| Checkout | Clean workspace, read the version from `app.py`, name the build `#N vX.Y.Z` | – |
| Install / Lint | Fresh virtualenv, `compileall`, `flake8` | syntax or style errors |
| Unit tests | Pytest with JUnit and coverage reports (published in Jenkins) | a test fails or coverage < 90 % |
| SonarQube analysis & quality gate | Scanner in Docker, waits for the gate result | the **ACEest Gate** fails |
| Build artifact | `dist/aceest-fitness-X.Y.Z-build.N.tar.gz` + `build-info.txt` + `SHA256SUMS`, archived | – |
| Docker image | Test and production images, labelled with version and commit | the build fails |
| Tests inside the container | Pytest in the test image, then the production image is started and checked (`/health`, `/version`, runs as `app`) | a check fails |
| Push image to GHCR | Pushes `X.Y.Z-build.N` when a GHCR write token is configured, otherwise loads the image into Minikube | the push fails |
| Deploy to Kubernetes | `k8s/scripts/rolling-update.sh`: rolling update with **automatic `rollout undo`** if pods do not become ready | the rollout fails (after rolling back) |
| Smoke test | 10 health checks and an API call through the gateway | the new release misbehaves (then it is rolled back) |

## Kubernetes deployment strategies

All manifests are in [`k8s/`](k8s/) (details in [`k8s/README.md`](k8s/README.md)). Pods run as non-root with a read-only root filesystem under the `restricted` Pod Security level, with health probes, CPU / memory / ephemeral-storage limits and a 5 s `preStop` hand-over so replaced pods never drop requests. The nginx gateway gives each strategy its own path on NodePort `30080`.

| Strategy | How it works | Rollback | Measured in the lab |
|---|---|---|---|
| **Rolling update** | 4 pods replaced one at a time (`maxSurge 1`, `maxUnavailable 0`); Jenkins deploys every green build | `rollback.sh` (`kubectl rollout undo`); **automatic** when a rollout or smoke test fails | rollback, update to 1.2.0 and a broken release (auto rollback): 276 + 276 + 600 requests during the changes, **0 failed** |
| **Blue-green** | Blue (1.1.0) and green (1.2.0) run side by side; the live Service selector points at one colour | `blue-green.sh rollback`: switch back in one step | switch and rollback under load: 92 + 91 requests, **0 failed** |
| **Canary** | Stable and canary pods share one Service, so traffic follows the pod count: 4+1 → 20 %, 2+2 → 50 % | `canary.sh rollback`: canary scaled to 0 | 19/100 and 46/100 requests on the canary; promote under load: 207 requests, **0 failed** |
| **A/B testing** | Gateway splits users 50/50 by a hash of who they are, keeps them on their variant with a cookie, `X-Variant: A\|B` forces one | `ab-test.sh rollback`: variant B's Service selects the A pods | 9 / 11 of 20 users; same user always on the same variant; after rollback 20/20 B users served by A |
| **Shadow** | Live (1.1.0) answers; nginx `mirror` sends a copy of each request to the shadow (1.2.0) and discards its answer | scale the shadow to 0: users never saw it | 20/20 answers from live, 20 mirrored requests in the shadow pod's log |

```bash
k8s/scripts/deploy-all.sh                          # deploy everything (resets the strategies)
k8s/scripts/blue-green.sh status|switch|rollback
k8s/scripts/canary.sh status|start|increase|promote|rollback
k8s/scripts/ab-test.sh [users] | rollback | restore
k8s/scripts/shadow-check.sh [requests]
k8s/scripts/rolling-update.sh <image> [reason]     # used by Jenkins
k8s/scripts/rollback.sh [revision]
k8s/scripts/traffic.sh <path> [requests]           # which release answered
k8s/scripts/load-check.sh <path> [seconds]         # failed requests while something changes
```

## SonarQube quality gate

Jenkins analyses every commit with SonarQube (`sonar-project.properties`: Python sources, `Dockerfile` and the Kubernetes manifests, with the Pytest coverage and JUnit reports) and waits for the gate result. The **ACEest Gate** fails the build when, on the overall code, coverage is below 90 %, duplication is above 3 %, or the reliability, security or maintainability rating is worse than A, plus Sonar's recommended conditions on new code (no new issues, all hotspots reviewed, coverage ≥ 80 %, duplication ≤ 3 %).

The gate earned its place on the first run: build #1 **failed** on 21 findings (missing ephemeral-storage requests/limits in the manifests and a CSRF hotspot). After the fixes in PR #14 the current analysis shows **gate passed, 98.9 % coverage, 0 bugs, 0 vulnerabilities, 0 code smells, 0 security hotspots, 0 % duplication, A ratings**.

## The lab: Jenkins, SonarQube and Minikube

The whole environment runs in a GitHub Codespace (4 cores, 16 GB) and is created by scripts, so it can be rebuilt at any time:

```bash
scripts/lab/lab-up.sh      # = start-minikube.sh + start-sonarqube.sh + start-jenkins.sh + k8s/scripts/deploy-all.sh
gh codespace ports visibility 30080:public -c <codespace-name>     # publish the gateway
```

| Tool | Version | Set up by |
|---|---|---|
| Minikube / Kubernetes | 1.39 / 1.37 (containerd) | `start-minikube.sh` (`--ports=30080:30080`) |
| SonarQube Community Build | 26.11 (Docker) | `start-sonarqube.sh`: admin password, project, ACEest Gate, analysis token |
| Jenkins LTS | 2.580.3 | `start-jenkins.sh` + **Configuration as Code** ([`jenkins/casc.yaml`](jenkins/casc.yaml)): admin user, credentials, SonarQube server and the pipeline job (Job DSL), plugins from [`jenkins/plugins.txt`](jenkins/plugins.txt) |

Generated passwords and tokens are kept only in `~/.aceest-lab/secrets.env` (mode 600) on the lab machine and never in the repository.

## Versions and Git workflow

| Version | Changes |
|---|---|
| `v1.0.0` | Flask API rebuilt from the desktop app: clients, programs, BMI, membership, progress, workouts, metrics |
| `v1.1.0` | `/version` endpoint, `X-App-Version` / `X-App-Track` headers, `ACEest_Fitness.py` entry point, OCI image labels |
| `v1.2.0` | `/clients/<id>/summary` client report, weight-progress and adherence helpers |

- `main` always holds working code. Work happens on short-lived branches (`feature/*`, `infra/*`, `ci/*`, `fix/*`, `docs/*`) merged through **pull requests** after the pipeline passes.
- Commit messages follow [Conventional Commits](https://www.conventionalcommits.org/) (`feat:`, `fix:`, `ci:`, `docs:`, …).
- Tags: `legacy-v1.0` … `legacy-v3.2.4` for the original desktop versions, `v1.0.0`, `v1.1.0`, `v1.2.0` for releases, each with a GitHub release. Creating a release pushes its `vX.Y.Z` tag, which runs `publish.yml` (as for 1.2.0); 1.0.0 and 1.1.0 were tagged before the workflow existed and were published with its manual run on those tags.

## Evidence (Assignment 2)

All images are in [`docs/evidence/`](docs/evidence/). Terminal images are transcripts of the real commands run in the lab (repeated `Waiting for deployment` progress lines are shortened).

### Live cluster and registry

![Gateway status page](docs/evidence/01-gateway-status-page.png)
*Gateway status page: every strategy path and the release that answers it.*

![Images pulled from GHCR](docs/evidence/02-k8s-images-from-ghcr.png)
*The strategy pods run the release images pulled from GHCR: the kubelet's "Successfully pulled" events and pod image digests that match the registry.*

![GHCR versions](docs/evidence/22-ghcr-versions.png)
*GitHub Container Registry with all versions: 1.2.0 (latest), 1.1.0 and 1.0.0.*

### Deployment strategies and rollbacks

![Rolling update rollback](docs/evidence/03-rolling-rollback.png)
*Rolling update: rollback to the previous revision while 276 requests were sent, none failed.*

![Rolling update](docs/evidence/04-rolling-update.png)
*Rolling update to the GHCR release 1.2.0 under live traffic: 0 failed requests.*

![Automatic rollback](docs/evidence/05-rolling-auto-rollback.png)
*A broken release (missing image tag): the new pod never becomes ready, the progress deadline is exceeded and the script rolls back automatically. 600 requests, 0 failed.*

![Blue-green](docs/evidence/06-blue-green.png)
*Blue-green: switch to green and roll back to blue, both in one step and without failed requests.*

![Canary](docs/evidence/07-canary.png)
*Canary: 20 % → 50 % → rollback, then a second canary promoted under load (207 requests, 0 failed).*

![A/B testing](docs/evidence/08-ab-testing.png)
*A/B testing: 50/50 split per user, sticky variant, cookie, forced variant, then the rollback that sends B users to A.*

![Shadow](docs/evidence/09-shadow.png)
*Shadow: users only get live answers while the shadow pod receives every request; scaling the shadow away does not affect users.*

![Cluster state](docs/evidence/10-cluster-state.png)
*Every deployment, service and pod in the `aceest` namespace.*

### Jenkins

![Jenkins job](docs/evidence/11-jenkins-job.png)
*Job page: builds named after their version, archived artifacts and the test trend (119 → 132 tests).*

![Jenkins build 3 stages](docs/evidence/12-jenkins-build-3-stages.png)
*Build #3 (v1.2.0): every stage green, from checkout to the Kubernetes deployment and smoke test.*

![Jenkins build 3](docs/evidence/13-jenkins-build-3.png)
*Build #3 was started by an SCM change and produced the versioned artifact `aceest-fitness-1.2.0-build.3.tar.gz`.*

![Jenkins tests](docs/evidence/14-jenkins-test-report.png)
*JUnit report: 132 tests passed.*

![Jenkins SCM polling](docs/evidence/15-jenkins-scm-polling.png)
*Git polling log: Jenkins checks GitHub every 2 minutes.*

![Jenkins console](docs/evidence/16-jenkins-build-3-console.png)
*Console excerpt of build #3, one block per stage.*

### SonarQube

![SonarQube gate history](docs/evidence/17-sonarqube-gate-history.png)
*The gate stopped build #1; the 21 findings were fixed, and builds #2 and #3 passed.*

![SonarQube overview](docs/evidence/18-sonarqube-overview.png)
*Project overview: quality gate passed, A ratings, 98.9 % coverage, 0 % duplication.*

![SonarQube quality gate](docs/evidence/19-sonarqube-quality-gate.png)
*The ACEest Gate conditions.*

![SonarQube activity](docs/evidence/20-sonarqube-activity.png)
*Analysis history: failed → passed (1.1.0) → 1.2.0.*

### GitHub

![GHCR package](docs/evidence/21-ghcr-package.png)
*Public container package linked to the repository.*

![GitHub Actions](docs/evidence/23-github-actions.png)
*GitHub Actions: CI on every push and pull request, and the release publish runs.*

![GitHub releases](docs/evidence/24-github-releases.png)
*Releases v1.0.0, v1.1.0 and v1.2.0.*

![Pull requests](docs/evidence/25-pull-requests.png)
*Every change merged through a pull request.*

## Evidence (Assignment 1)

The Assignment 1 screenshots (Git history, local tests, Docker, the first Jenkins pipeline and GitHub Actions) are in [`docs/screenshots/`](docs/screenshots/):

| | | |
|---|---|---|
| [GitHub repository](docs/screenshots/01_github_repo.png) | [Git history](docs/screenshots/02_git_history.png) | [Pull requests](docs/screenshots/03_pull_requests.png) |
| [Pytest (local)](docs/screenshots/04_pytest_local.png) | [Compile and lint](docs/screenshots/05_build_lint_local.png) | [Docker build](docs/screenshots/06_docker_build.png) |
| [Pytest in container](docs/screenshots/07_docker_tests_in_container.png) | [Docker run](docs/screenshots/08_docker_run.png) | [Jenkins login](docs/screenshots/09_jenkins_login.png) |
| [Jenkins dashboard](docs/screenshots/10_jenkins_dashboard.png) | [Jenkins job](docs/screenshots/11_jenkins_job_page.png) | [Jenkins stage view](docs/screenshots/12_jenkins_stage_view.png) |
| [Jenkins changes](docs/screenshots/13_jenkins_changes.png) | [Jenkins build running](docs/screenshots/14_jenkins_build_running.png) | [Jenkins console](docs/screenshots/15_jenkins_console.png) |
| [Jenkins build history](docs/screenshots/16_jenkins_build_history.png) | [GitHub Actions runs](docs/screenshots/17_github_actions_runs.png) | [GitHub Actions run on main](docs/screenshots/18_github_actions_main_run.png) |
| [Pytest in container (Actions)](docs/screenshots/19_github_actions_pytest_in_container.png) | [CI/CD diagram](docs/screenshots/20_cicd_diagram.png) | |
