// Jenkins CI/CD pipeline for ACEest Fitness & Gym.
//
// Jenkins polls GitHub every 2 minutes; every new commit on main goes through:
//   Checkout -> Install -> Lint -> Unit tests -> SonarQube analysis + quality gate -> Build artifact
//   -> Docker image -> Tests inside the container -> Push to GHCR -> Rolling update on Kubernetes -> Smoke test
// A release that does not become healthy is rolled back to the last stable version automatically.
//
// Agent requirements: python3, docker, kubectl (pointing at the cluster), minikube, curl, jq.
// Jenkins itself is configured as code: see jenkins/casc.yaml and scripts/lab/start-jenkins.sh.

pipeline {
    agent any

    options {
        skipDefaultCheckout()
        timestamps()
        timeout(time: 30, unit: 'MINUTES')
        buildDiscarder(logRotator(numToKeepStr: '30', artifactNumToKeepStr: '30'))
        disableConcurrentBuilds()
    }

    triggers {
        // GitHub webhooks cannot reach this Jenkins, so it polls the repository for new commits
        pollSCM('H/2 * * * *')
    }

    parameters {
        booleanParam(name: 'DEPLOY', defaultValue: true,
                     description: 'Roll the new image out to Kubernetes after a green build')
    }

    environment {
        IMAGE_REPO = 'ghcr.io/2025tm93050/aceest-fitness'
        GATEWAY_URL = 'http://localhost:30080'
        SONAR_SCANNER_IMAGE = 'sonarsource/sonar-scanner-cli:latest'
    }

    stages {
        stage('Checkout') {
            steps {
                cleanWs()
                checkout scm
                script {
                    // An explicit "checkout scm" does not fill env.GIT_COMMIT (only the default checkout does)
                    env.GIT_COMMIT = sh(script: 'git rev-parse HEAD', returnStdout: true).trim()
                    env.GIT_SHORT = sh(script: 'git rev-parse --short HEAD', returnStdout: true).trim()
                    env.APP_VERSION = sh(script: '''grep -oP '^APP_VERSION = "\\K[^"]+' app.py''',
                                         returnStdout: true).trim()
                    env.IMAGE_TAG = "${env.APP_VERSION}-build.${env.BUILD_NUMBER}"
                    currentBuild.displayName = "#${env.BUILD_NUMBER} v${env.APP_VERSION}"
                    currentBuild.description = "${env.GIT_SHORT} -> ${env.IMAGE_REPO}:${env.IMAGE_TAG}"
                }
                sh 'git log -1 --format="Building commit %h by %an: %s"'
            }
        }

        stage('Install dependencies') {
            steps {
                sh '''
                    python3 -m venv .venv
                    .venv/bin/pip install --quiet --upgrade pip
                    .venv/bin/pip install --quiet -r requirements-dev.txt
                    .venv/bin/python --version
                '''
            }
        }

        stage('Lint') {
            steps {
                sh '.venv/bin/python -m compileall -q ACEest_Fitness.py app.py fitness.py tests'
                sh '.venv/bin/flake8 . --count --show-source --statistics'
            }
        }

        stage('Unit tests') {
            steps {
                sh '''
                    .venv/bin/pytest -v --junitxml=reports/junit.xml \
                        --cov=app --cov=fitness --cov=ACEest_Fitness \
                        --cov-report=term-missing --cov-report=xml:reports/coverage.xml \
                        --cov-fail-under=90
                '''
            }
            post {
                always {
                    junit 'reports/junit.xml'
                }
            }
        }

        stage('SonarQube analysis & quality gate') {
            steps {
                withSonarQubeEnv('sonarqube') {
                    // sonar.qualitygate.wait makes the scanner fail when the "ACEest Gate" is not passed
                    sh '''
                        set +x
                        export SONAR_TOKEN="$SONAR_AUTH_TOKEN"
                        set -x
                        docker run --rm --network host --user "$(id -u):$(id -g)" \
                            -e SONAR_HOST_URL -e SONAR_TOKEN -e SONAR_USER_HOME="$WORKSPACE/.sonar-home" \
                            -v "$WORKSPACE:$WORKSPACE" -w "$WORKSPACE" \
                            "$SONAR_SCANNER_IMAGE" \
                            -Dsonar.projectBaseDir="$WORKSPACE" \
                            -Dsonar.projectVersion="$APP_VERSION" \
                            -Dsonar.qualitygate.wait=true \
                            -Dsonar.qualitygate.timeout=300
                    '''
                }
            }
        }

        stage('Build artifact') {
            steps {
                sh '''
                    mkdir -p dist
                    artifact="dist/aceest-fitness-${APP_VERSION}-build.${BUILD_NUMBER}.tar.gz"
                    tar -czf "$artifact" ACEest_Fitness.py app.py fitness.py requirements.txt Dockerfile k8s
                    printf 'version=%s\\nbuild=%s\\ncommit=%s\\nimage=%s:%s\\n' \
                        "$APP_VERSION" "$BUILD_NUMBER" "$GIT_COMMIT" "$IMAGE_REPO" "$IMAGE_TAG" > dist/build-info.txt
                    (cd dist && sha256sum ./*.tar.gz > SHA256SUMS)
                    ls -l dist
                '''
            }
        }

        stage('Docker image') {
            steps {
                sh 'docker build --target test -t "aceest-fitness:test-$BUILD_NUMBER" .'
                sh '''
                    docker build --target production \
                        --build-arg APP_VERSION="$APP_VERSION" --build-arg VCS_REF="$GIT_COMMIT" \
                        -t "$IMAGE_REPO:$IMAGE_TAG" .
                    docker image inspect "$IMAGE_REPO:$IMAGE_TAG" \
                        --format 'image_id={{.Id}} size_bytes={{.Size}}' | tee -a dist/build-info.txt
                '''
            }
        }

        stage('Tests inside the container') {
            steps {
                sh 'docker run --rm "aceest-fitness:test-$BUILD_NUMBER" python -m pytest -q -p no:cacheprovider'
                sh '''
                    docker run -d --name "smoke-$BUILD_NUMBER" -p 127.0.0.1::5000 "$IMAGE_REPO:$IMAGE_TAG"
                    port="$(docker port "smoke-$BUILD_NUMBER" 5000/tcp | head -n 1 | cut -d: -f2)"
                    for _ in $(seq 1 20); do curl -fs "http://127.0.0.1:$port/health" && break; sleep 1; done
                    echo
                    curl -fs "http://127.0.0.1:$port/version" | jq -e --arg v "$APP_VERSION" '.version == $v'
                    test "$(docker exec "smoke-$BUILD_NUMBER" id -un)" = app
                '''
            }
            post {
                always {
                    sh 'docker rm -f "smoke-$BUILD_NUMBER" >/dev/null 2>&1 || true'
                }
            }
        }

        stage('Push image to GHCR') {
            steps {
                withCredentials([usernamePassword(credentialsId: 'ghcr-credentials',
                                                  usernameVariable: 'REGISTRY_USER',
                                                  passwordVariable: 'REGISTRY_TOKEN')]) {
                    script {
                        def status = sh(returnStatus: true, script: '''
                            set +x
                            if [ -z "$REGISTRY_TOKEN" ] || [ "$REGISTRY_TOKEN" = "none" ]; then exit 3; fi
                            echo "$REGISTRY_TOKEN" | docker login ghcr.io -u "$REGISTRY_USER" --password-stdin
                            set -x
                            docker push "$IMAGE_REPO:$IMAGE_TAG"
                            docker logout ghcr.io
                        ''')
                        if (status == 3) {
                            echo 'No GHCR token configured: loading the image straight into Minikube instead'
                            sh 'minikube image load "$IMAGE_REPO:$IMAGE_TAG"'
                        } else if (status != 0) {
                            error("Push to GHCR failed (exit code ${status})")
                        }
                    }
                }
            }
        }

        stage('Deploy to Kubernetes (rolling update)') {
            when {
                expression { return params.DEPLOY }
            }
            steps {
                // rolling-update.sh undoes the rollout itself if the new pods never become ready
                sh 'k8s/scripts/rolling-update.sh "$IMAGE_REPO:$IMAGE_TAG" "Jenkins #$BUILD_NUMBER: v$APP_VERSION ($GIT_SHORT)"'
                script {
                    env.DEPLOYED = 'true'
                }
            }
        }

        stage('Smoke test') {
            when {
                expression { return params.DEPLOY }
            }
            steps {
                sh 'k8s/scripts/smoke-test.sh "$GATEWAY_URL/rolling" "$APP_VERSION"'
            }
        }
    }

    post {
        success {
            archiveArtifacts artifacts: 'dist/**, reports/*.xml', fingerprint: true
        }
        failure {
            script {
                if (env.DEPLOYED == 'true') {
                    echo 'The new release failed its smoke test: rolling back to the last stable release'
                    sh 'k8s/scripts/rollback.sh'
                }
            }
        }
        always {
            sh 'docker image rm "aceest-fitness:test-$BUILD_NUMBER" >/dev/null 2>&1 || true'
            echo "Result: ${currentBuild.currentResult} - ${env.JOB_NAME} #${env.BUILD_NUMBER} (v${env.APP_VERSION})"
        }
    }
}
