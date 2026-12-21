# Azure Task Board

A simple task board web app that runs in a Docker container on Azure Container Apps.
Every push to `main` is tested and deployed automatically with GitHub Actions, and the
app is monitored with Prometheus and Grafana.

**Live:** https://taskboard-app.ashyocean-8e32dc73.koreacentral.azurecontainerapps.io

![Task board running on Azure](screenshots/app.png)

## Tech stack

- Node.js / Express (backend and REST API)
- HTML, CSS, JavaScript (frontend)
- Docker and Docker Compose
- GitHub Actions (CI/CD)
- GitHub Container Registry
- Azure Container Apps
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

This creates the resource group, Container Apps environment, Container App and a
service principal. Add the JSON it prints as a repository secret named
`AZURE_CREDENTIALS`. After that, every push to `main` deploys automatically.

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

![Grafana dashboard](screenshots/grafana.png)

Prometheus scrapes both the local container and the live Azure app:

![Prometheus targets](screenshots/prometheus.png)

## Project structure

```
.github/workflows/   CI/CD pipeline
infra/               Azure setup and cleanup scripts
monitoring/          Prometheus config and Grafana dashboard
screenshots/         Images used in this README
src/                 Express server and frontend
test/                Unit tests
Dockerfile
docker-compose.yml
```

## Author

Dinushi Gunawardhana
