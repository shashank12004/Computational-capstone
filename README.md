# Cloud DevOps Deployment and Rollback Automation

**Course topic:** ENSP401 Topic 15 – Cloud DevOps Deployment and Rollback  
**Mode:** Local Docker-based deployment simulation on Windows. This is not an actual AWS deployment.

#No comments added 

## 1. Architecture

GitHub push -> Jenkins pipeline -> Maven build and JUnit tests -> Docker image -> local Docker deployment -> HTTP health check -> promote new version or restore previous container.

## 2. Prerequisites

- Windows 10/11
- JDK 17
- Internet access for the first Maven Wrapper run (it downloads Maven 3.9.11 into the project-local `.tools` folder); alternatively install Maven and ensure `mvn` is on PATH
- Git for Windows
- Docker Desktop running with Linux containers
- Jenkins running on the same Windows machine
- Jenkins Pipeline and Git plugins

Verify in PowerShell:
```powershell
java -version
git --version
docker version
docker info
```

## 3. Run locally first

Open PowerShell in the project directory:
```powershell
.\mvnw.cmd -B clean package
```

The included `mvnw.cmd` bootstraps a local Maven distribution on first use, so you do not need to install Maven separately. If the Apache download host is unavailable, install Maven manually and run `mvn clean package` instead.

If this succeeds, run:
```powershell
.\mvnw.cmd spring-boot:run
```

Check:
- http://localhost:8080/api/hello
- http://localhost:8080/api/version
- http://localhost:8080/api/health
- http://localhost:8080/actuator/health

Stop the local application with Ctrl+C before testing Docker on port 8080.

## 4. Build and run Docker manually

```powershell
.\mvnw.cmd -B clean package
docker build -t cloud-devops-app:v1.0 .
docker run -d --name cloud-app-current -p 8080:8080 -e APP_VERSION=1.0 cloud-devops-app:v1.0
Invoke-RestMethod http://localhost:8080/api/health
```

Remove this manually started container before using the deployment script:
```powershell
docker rm -f cloud-app-current
```

## 5. Demonstrate deployment and rollback manually

Build two image tags (same code is okay for the first smoke test):
```powershell
docker build -t cloud-devops-app:v1.0 .
docker build -t cloud-devops-app:v2.0 .
```

Deploy v1:
```powershell
.\scripts\deploy.ps1 -Image cloud-devops-app:v1.0 -Port 8080
```

Check current version:
```powershell
Invoke-RestMethod http://localhost:8080/api/version
```

Attempt a deliberately unhealthy v2. The script sets APP_HEALTH_FAIL=true, causing the health endpoint to report DOWN:
```powershell
.\scripts\deploy.ps1 -Image cloud-devops-app:v2.0 -Port 8080 -SimulateFailure
```

The command should return a non-zero exit code after restoring v1. Verify:
```powershell
Invoke-RestMethod http://localhost:8080/api/version
```

The returned version should still identify the previous healthy deployment. The image tag is included in the `APP_VERSION` value for deployment traceability.

To deploy a healthy v2:
```powershell
.\scripts\deploy.ps1 -Image cloud-devops-app:v2.0 -Port 8080
```

## 6. Configure Jenkins

### Important Windows service note
Jenkins must run under a Windows account that can access the Docker Desktop engine and the project workspace. If Jenkins is installed as a Windows service and Docker commands fail with a named-pipe/permission error, configure the Jenkins service to log on as your Windows user (Services -> Jenkins -> Properties -> Log On), then restart Jenkins and Docker Desktop. Alternatively, launch Jenkins from a terminal under your logged-in Windows user. Do not expose the Docker daemon over an unauthenticated TCP port.

### Create a GitHub repository
1. Create an empty GitHub repository, for example `cloud-devops-rollback`.
2. In this extracted project directory run:
```powershell
git init
git add .
git commit -m "Initial cloud DevOps capstone"
git branch -M main
git remote add origin https://github.com/YOUR-USERNAME/cloud-devops-rollback.git
git push -u origin main
```
Replace YOUR-USERNAME with your GitHub username.

### Create Jenkins pipeline
1. Open http://localhost:8080.
2. Select **New Item** -> name `cloud-devops-rollback` -> **Pipeline**.
3. Under Pipeline, select **Pipeline script from SCM**.
4. SCM = **Git**; enter your GitHub repository URL; branch = `*/main`; script path = `Jenkinsfile`.
5. Save and select **Build Now**.

For a public repository no GitHub credential is required. For a private repository, add a GitHub credential in Jenkins Credentials and select it in the job configuration.

The Jenkins agent must have Java 17, Git, Docker CLI, Docker Desktop engine access and PowerShell available on PATH. The pipeline uses Windows PowerShell steps and `mvnw.cmd`.

## 7. Demonstrate automatic rollback in Jenkins

1. Run a normal build with `SIMULATE_FAILURE` unchecked. Confirm a healthy container is deployed.
2. Run the parameterized build with `SIMULATE_FAILURE` checked.
3. The candidate container will report DOWN, the deployment script will remove it, and the prior container will be restarted.
4. Confirm the pipeline reports failure for the attempted release and the previous application is still healthy.

The first deployment cannot roll back if there is no previous stable container. Deploy a healthy version first.

## 8. Minimum test evidence

| Test | Action | Expected result |
|---|---|---|
| 1 | Maven clean package | BUILD SUCCESS |
| 2 | Call `/api/hello` | Application JSON returned |
| 3 | Call `/api/version` | Current version returned |
| 4 | Deploy healthy v1 | Health status UP |
| 5 | Deploy candidate with `-SimulateFailure` | Candidate rejected |
| 6 | Check endpoint after failed deployment | Previous version restored and UP |
| 7 | Jenkins build with normal parameter | Pipeline succeeds |
| 8 | Jenkins build with failure parameter | Deployment stage fails but rollback is attempted |

Record actual build/deploy/rollback times and Docker image size. Do not invent measurements. State the machine configuration and that results are from a local simulation.

## 9. Cloud service model and responsibility discussion

This prototype uses local Docker containers, not a public cloud provider. For the report, describe the local host as the infrastructure layer in the simulation. If explaining how it would map to AWS, EC2 would provide compute and ECR would store images, but those services are not deployed in this version.

In the local simulation, the project team is responsible for host OS updates, Docker configuration, application security, image management, Jenkins credentials and backups.

## 10. Limitations

- Single Windows host; not highly available.
- Local Docker is a simulation, not public-cloud deployment.
- No load balancer or multi-node orchestration.
- The sample health endpoint is intentionally simple.
- Jenkins webhook configuration is optional; the job can be run manually. For automatic GitHub triggers, configure a webhook and enable the GitHub hook trigger in the Jenkins job.

## 11. Submission checklist

- Source code and setup instructions
- Architecture diagram (create from the README workflow)
- Service/deployment model explanation
- Provider/customer or host/team responsibility table
- At least five test cases with screenshots/logs
- Measured performance and resource/cost comparison
- 6–10 page report
- 8–10 slide presentation
- 8–10 minute demo and individual viva preparation

## 12. Demo sequence

1. Show GitHub repository and Jenkins pipeline.
2. Run a successful build and deployment.
3. Open `/api/version` and `/api/health`.
4. Trigger a build with `SIMULATE_FAILURE=true`.
5. Show the failed candidate health check and rollback logs.
6. Open `/api/version` again and prove the previous version is running.
