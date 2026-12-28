
pipeline {
    agent any

    options {
        timestamps()
        disableConcurrentBuilds()
    }

    environment {
        DOCKERHUB_REPO = 'dhiaf10/k8s-cicd-app'
    }

    stages {
        stage('Checkout') {
            steps {
                echo 'Repository checked out by Jenkins.'
            }
        }

        stage('Build Docker Image') {
            steps {
                sh '''
                    set -eu

                    IMAGE="${DOCKERHUB_REPO}:ci-${BUILD_NUMBER}"

                    echo "Building image: ${IMAGE}"
                    docker build -t "$IMAGE" .
                '''
            }
        }

        stage('Test Application') {
            steps {
                sh '''
                    set -eu

                    IMAGE="${DOCKERHUB_REPO}:ci-${BUILD_NUMBER}"
                    TEST_CONTAINER="cicd-ci-test-${BUILD_NUMBER}"

                    docker rm -f "$TEST_CONTAINER" >/dev/null 2>&1 || true

                    docker run -d \
                        --name "$TEST_CONTAINER" \
                        "$IMAGE"

                    echo "Waiting for Nginx..."

                    for attempt in $(seq 1 15); do
                        if docker exec "$TEST_CONTAINER" sh -c \
                            "wget -qO- http://127.0.0.1/ | grep -F 'Application Version: v2'"
                        then
                            echo "Application test passed!"
                            exit 0
                        fi

                        echo "Attempt ${attempt}/15: waiting..."
                        sleep 2
                    done

                    docker logs "$TEST_CONTAINER"
                    exit 1
                '''
            }
        }

        stage('Push to Docker Hub') {
            steps {
                withCredentials([
                    usernamePassword(
                        credentialsId: 'dockerhub-creds',
                        usernameVariable: 'DOCKERHUB_USER',
                        passwordVariable: 'DOCKERHUB_TOKEN'
                    )
                ]) {
                    sh '''
                        set +x

                        IMAGE="${DOCKERHUB_REPO}:ci-${BUILD_NUMBER}"

                        echo "$DOCKERHUB_TOKEN" | docker login \
                            --username "$DOCKERHUB_USER" \
                            --password-stdin

                        docker push "$IMAGE"

                        docker logout
                    '''
                }
            }
        }
    }

    post {
        always {
            sh '''
                TEST_CONTAINER="cicd-ci-test-${BUILD_NUMBER}"
                docker rm -f "$TEST_CONTAINER" >/dev/null 2>&1 || true
            '''
            echo 'Pipeline cleanup completed.'
        }

        success {
            echo 'CI pipeline and Docker Hub push completed successfully!'
        }

        failure {
            echo 'Pipeline failed. Check the Console Output.'
        }
    }
}

