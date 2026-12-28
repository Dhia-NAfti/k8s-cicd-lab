pipeline {
    agent any

    options {
        timestamps()
        disableConcurrentBuilds()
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

                    IMAGE="k8s-cicd-app:ci-${BUILD_NUMBER}"

                    echo "Building image: ${IMAGE}"
                    docker build -t "$IMAGE" .
                '''
            }
        }

        stage('Test Application') {
            steps {
                sh '''
                    set -eu

                    IMAGE="k8s-cicd-app:ci-${BUILD_NUMBER}"
                    TEST_CONTAINER="cicd-ci-test-${BUILD_NUMBER}"

                    # Remove any previous test container
                    docker rm -f "$TEST_CONTAINER" >/dev/null 2>&1 || true

                    # Start the application
                    docker run -d \
                        --name "$TEST_CONTAINER" \
                        "$IMAGE"

                    # Verify the application response
                    echo "Checking application HTTP response..."

                    docker exec "$TEST_CONTAINER" sh -c \
                        "wget -qO- http://127.0.0.1/ | grep -F 'Application Version: v2'"

                    echo "Application test passed!"
                '''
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
            echo 'CI pipeline completed successfully!'
        }

        failure {
            echo 'CI pipeline failed. Check the stage logs.'
        }
    }
}
