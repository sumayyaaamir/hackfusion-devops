// The same steps as the GitHub Actions pipeline, using the same scripts.
pipeline {
    agent any

    options {
        timestamps()
        disableConcurrentBuilds()
        timeout(time: 60, unit: 'MINUTES')
        buildDiscarder(logRotator(numToKeepStr: '10'))
    }

    environment {
        TAG = "jenkins-${env.BUILD_NUMBER}"
    }

    stages {
        stage('Checkout') {
            steps { checkout scm }
        }
        stage('Unit tests') {
            steps { sh 'ci/unit-tests.sh' }
        }
        stage('SonarQube') {
            steps { sh 'ci/sonar.sh' }
        }
        stage('Build images') {
            steps { sh 'ci/build.sh' }
        }
        stage('Trivy scan') {
            steps { sh 'ci/trivy.sh' }
        }
        stage('Browser tests') {
            steps { sh 'ci/ui-tests.sh' }
        }
        stage('Push images') {
            // Runs when a registry is configured in Jenkins (see jenkins/README.md).
            when { expression { env.PUSH_REGISTRY } }
            steps {
                withCredentials([usernamePassword(credentialsId: 'registry', usernameVariable: 'REG_USER', passwordVariable: 'REG_PASS')]) {
                    sh '''
                        echo "$REG_PASS" | docker login "${PUSH_REGISTRY%%/*}" -u "$REG_USER" --password-stdin
                        for tier in frontend backend database; do
                            docker tag "hackfusion/$tier:$TAG" "$PUSH_REGISTRY/$tier:$TAG"
                            docker push "$PUSH_REGISTRY/$tier:$TAG"
                        done
                    '''
                }
            }
        }
        stage('Deploy') {
            steps { sh 'ci/deploy-compose.sh' }
        }
    }

    post {
        always {
            junit 'test-results/*.xml'
            archiveArtifacts artifacts: 'test-results/**', allowEmptyArchive: true
        }
    }
}
