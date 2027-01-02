# Azure Task Board

**Live:** https://taskboard-app.ashyocean-8e32dc73.koreacentral.azurecontainerapps.io

## What is this project?

Azure Task Board is a simple web app where you can add tasks, mark them as done and
delete them. It runs in a Docker container on Azure Container Apps.

The app is small on purpose. The main part of the project is the DevOps work around it:
every push to `main` is tested and deployed automatically with GitHub Actions, and the
app is monitored with Prometheus and Grafana.

![Task board running on Azure](screenshots/app.png)

## Aim and objectives

**Aim:** to learn DevOps tools by using them to take a small web app from code to the cloud.

**Objectives:**

- Build a simple task board with a REST API
- Package the app in a Docker container
- Test and deploy every change automatically with GitHub Actions
- Host the app on Azure and describe the Azure resources with Terraform
- Sign in to Azure from GitHub without storing a password
- Monitor the app with Prometheus and Grafana

## Tech stack

- Node.js / Express (backend and REST API)
- HTML, CSS, JavaScript (frontend)
- Docker and Docker Compose
- GitHub Actions (CI/CD)
- GitHub Container Registry
- Azure Container Apps
- Terraform (Azure infrastructure as code)
- Prometheus and Grafana

## How it works

```
git push -> GitHub Actions -> run tests -> build image -> push to ghcr.io -> deploy to Azure Container Apps
                                                                                   |
                                              Prometheus scrapes /metrics <--------+
                                                        |
                                                     Grafana
```

1. Pushing to `main` starts the workflow in `.github/workflows/ci-cd.yml`.
2. The test job runs the unit tests and checks that the Docker image builds.
3. If tests pass, the image is pushed to GitHub Container Registry and the
   Container App is updated to the new image.
4. A smoke test checks the live app after deployment.
5. Prometheus collects metrics from `/metrics` and Grafana displays them.

![GitHub Actions pipeline](screenshots/pipeline.png)

## API endpoints

| Method | Endpoint          | Description              |
|--------|-------------------|--------------------------|
| GET    | `/api/tasks`      | List tasks               |
| POST   | `/api/tasks`      | Add a task               |
| PATCH  | `/api/tasks/:id`  | Mark a task done / undone |
| DELETE | `/api/tasks/:id`  | Delete a task            |
| GET    | `/api/info`       | Environment and version  |
| GET    | `/health`         | Health check             |
| GET    | `/metrics`        | Prometheus metrics       |

## Running locally

Requirements: Node.js 22, Docker Desktop

```bash
npm install
npm test
npm start          # http://localhost:3000
```

With Docker and monitoring:

```bash
docker compose up --build
```

| Service    | URL                    |
|------------|------------------------|
| App        | http://localhost:3000  |
| Prometheus | http://localhost:9090  |
| Grafana    | http://localhost:3001  |

Grafana login is `admin` / `admin`. The dashboard is loaded automatically from
`monitoring/grafana/dashboards`.

## Deployment

Azure resources are created once with:

```bash
bash infra/setup.sh
```

This creates the resource group, Container Apps environment, Container App and an
identity for GitHub Actions. The pipeline signs in to Azure with OpenID Connect (OIDC),
so no Azure password is stored in GitHub. Add the three values the script prints as
repository secrets: `AZURE_CLIENT_ID`, `AZURE_TENANT_ID` and `AZURE_SUBSCRIPTION_ID`.
After that, every push to `main` deploys automatically.

After deploying, the pipeline checks that the live app reports the new commit
version before the run is marked as successful.

### Terraform

The resource group, Container Apps environment and Container App are described as code
in `infra/terraform`. `setup.sh` creates them the first time, together with the GitHub
Actions identity. Terraform then imports those same resources, so nothing is created twice.

Run it in Azure Cloud Shell (Bash):

```bash
cd infra/terraform
export TF_VAR_subscription_id=$(az account show --query id -o tsv)
terraform init
terraform plan -out=taskboard.tfplan
```

The first plan should say `3 to import, 0 to add` and `0 to destroy`. If it does, run:

```bash
terraform apply taskboard.tfplan
```

- The pipeline still deploys new versions. Terraform ignores the image and the app's
  environment variables, so it does not undo a deployment.
- `prevent_destroy` stops Terraform from deleting the live app by mistake.
- The state file is not committed, because it can contain sensitive values. If it is
  lost, running the steps above imports the resources again.

### Clean up

To delete everything:

```bash
bash infra/cleanup.sh
```

## Monitoring

The Grafana dashboard shows:

- Requests per second
- Response time (95th percentile)
- Error rate (4xx / 5xx)
- Memory usage
- Open and completed tasks
- Whether the app is up

Requests to `/metrics` and `/health` are not counted, so the graphs only show real traffic.

![Grafana dashboard](screenshots/grafana.png)

Prometheus scrapes both the local container and the live Azure app:

![Prometheus targets](screenshots/prometheus.png)

## Results and discussion

### Results

- The app is live on Azure and can be opened from the link at the top.
- A push to `main` is tested, built and deployed without manual steps. One run on the
  latest version finished in 1 minute 13 seconds.
- After that deployment, the live app showed the same version as the commit (`38ee53c`).
- All 6 automated tests pass. They cover the health check, creating, updating and deleting
  a task, rejecting an empty title, the metrics, the 100 task limit and the rate limit.
- Grafana shows data from both the local container and the live Azure app.

### Discussion

Automatic deployment makes small changes easy to release. If a test fails, the new version
is not deployed. The smoke test also checks that the live app is really running the new
commit, not only that the page opens.

Letting the app scale to zero means it does not run when nobody uses it. The downside is
that the first visit after a quiet period is slower, because the app has to start again.

### Limitations

This is a demo project, so a few things are kept simple on purpose:

- **Tasks are stored in memory.** They reset when the app restarts, is redeployed,
  or scales to zero after being idle.
- **The board is public.** There is no login. To prevent abuse, the board is limited
  to 100 tasks and each client can make 30 changes per minute.
- **Monitoring keeps the app awake.** While Prometheus is running locally it scrapes
  the Azure app every 60 seconds, so the app does not scale to zero. Stop
  `docker compose` when you are not using it.

## What I learned

I built this project to learn DevOps tools by using them, because I want to build my
career in DevOps.

I learned what happens after a push: GitHub Actions runs the tests, builds a Docker image,
deploys it to Azure and then checks that the new version is live.

My first three pipeline runs failed. In the third one, the tests passed, but Azure couldn't
log in to my container registry to download the Docker image. I fixed it by moving my
images to GitHub Container Registry, where the image is public and Azure can download it.

## Future work

- Add a database, so tasks are saved when the app restarts

## Project structure

```
.github/workflows/   CI/CD pipeline
infra/               Azure setup and cleanup scripts
infra/terraform/     Azure resources as Terraform code
monitoring/          Prometheus config and Grafana dashboard
screenshots/         Images used in this README
src/                 Express server and frontend
test/                Unit tests
Dockerfile
docker-compose.yml
```

## Author

Dinushi Gunawardhana
