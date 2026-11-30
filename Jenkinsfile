pipeline {
    agent any

    options {
        timestamps()
        disableConcurrentBuilds()
    }

    parameters {
        booleanParam(
            name: 'SIMULATE_FAILURE',
            defaultValue: false,
            description: 'Set true to make the candidate health check fail and demonstrate rollback.'
        )
    }

    environment {
        IMAGE_NAME = 'cloud-devops-app'
        CONTAINER_NAME = 'cloud-app-current'
        APP_PORT = '8081'
    }

    stages {
        stage('Checkout') {
            steps {
                checkout scm
            }
        }

        stage('Build and Test') {
            steps {
                powershell '.\\mvnw.cmd -B clean package'
            }
        }

        stage('Build Docker Image') {
            steps {
                script {
                    env.IMAGE_TAG = "build-${env.BUILD_NUMBER}"
                }
                powershell '''
                    docker build -t "$env:IMAGE_NAME`:$env:IMAGE_TAG" .
                    if ($LASTEXITCODE -ne 0) { throw "Docker build failed" }
                '''
            }
        }

        stage('Deploy and Verify') {
            steps {
                powershell '''
                    $simulate = "$env:SIMULATE_FAILURE".ToLower() -eq "true"
                    .\\scripts\deploy.ps1 -Image "$env:IMAGE_NAME`:$env:IMAGE_TAG" -Port $env:APP_PORT -SimulateFailure:$simulate
                    if ($LASTEXITCODE -ne 0) { throw "Deployment/health check failed; rollback was attempted." }
                '''
            }
        }
    }

    post {
        always {
            powershell '''
                docker image ls "$env:IMAGE_NAME" --format "table {{.Repository}}:{{.Tag}}  {{.Size}}"
            '''
        }
        success {
            echo 'Build, test and deployment completed successfully.'
        }
        failure {
            echo 'Pipeline failed. Check the deployment output; the deployment script attempts rollback on health-check failure.'
        }
    }
}
