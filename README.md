# Containerised App on Azure with CI/CD

A small **Docker** app deployed to **Microsoft Azure** through a **GitHub Actions** pipeline, with **Grafana** dashboards for monitoring.

![App UI](docs/app-ui.png)
![Grafana dashboard](docs/grafana-dashboard.png)

---

## Part 0 – The big picture (read this first)

```
 You write code ──git push──▶ GitHub ──triggers──▶ GitHub Actions (CI/CD pipeline)
                                                     1. run tests
                                                     2. build Docker image
                                                     3. push image ──▶ GitHub Container Registry (ghcr.io)
                                                     4. tell Azure ──▶ Azure Container Apps runs the new image
                                                                                │
                                         Prometheus scrapes /metrics ◀──────────┘
                                                     │
                                                  Grafana shows graphs
```

| Concept | One-line meaning | Analogy |
|---|---|---|
| **App** | The program people use (here: a task board with a web UI) | The product |
| **Docker image** | Your app + Node.js + libraries packed into one file | A sealed lunch box with everything inside |
| **Container** | A running copy of an image | Opening the lunch box and eating |
| **Dockerfile** | The recipe that builds the image | The recipe card |
| **Container registry (ghcr.io)** | Online storage for images | A warehouse for lunch boxes |
| **Azure Container Apps** | Azure service that runs containers and gives you a public URL | A restaurant that serves your lunch box to customers |
| **CI (Continuous Integration)** | Automatically test every code change | A teacher checking every homework |
| **CD (Continuous Deployment)** | Automatically ship code that passed the tests | Delivery van that leaves as soon as food is approved |
| **GitHub Actions** | GitHub's robot that runs CI/CD steps from a YAML file | The kitchen robot |
| **Metrics** | Numbers about the app (requests/sec, errors, memory) | A car's dashboard readings |
| **Prometheus** | Collects metrics every 15 s and stores them | The black box recorder |
| **Grafana** | Draws graphs from Prometheus data | The dashboard screen |

## Project structure

```
├── src/
│   ├── app.js            Express API + metrics (the backend)
│   ├── server.js         Starts the web server
│   └── public/           The UI (HTML, CSS, JavaScript)
├── test/app.test.js      Automated tests run by the pipeline
├── Dockerfile            Recipe for the container image
├── .dockerignore         Files NOT to put in the image
├── docker-compose.yml    Runs app + Prometheus + Grafana locally
├── monitoring/           Prometheus config + ready-made Grafana dashboard
├── .github/workflows/ci-cd.yml   The CI/CD pipeline
└── infra/setup.sh        One-time Azure setup script (cleanup.sh deletes it all)
```

---

## Part 1 – Run the app on your computer (no Docker yet)

**Learn:** what a web app and an API are.

1. Install **Node.js 22 LTS** from https://nodejs.org and **Git** from https://git-scm.com.
2. In a terminal inside this folder:
   ```bash
   npm install      # downloads libraries listed in package.json
   npm test         # runs the 4 automated tests – should say "pass 4"
   npm start        # starts the app
   ```
3. Open http://localhost:3000 – add, tick and delete tasks.
4. Open http://localhost:3000/api/tasks – this is the **API** the UI talks to (raw JSON).
5. Open http://localhost:3000/metrics – these are the **metrics** Prometheus will read.

✅ Checkpoint: you can explain that the UI (browser) calls the API (server) with `fetch()`.

## Part 2 – Put the app in a container (Docker)

**Learn:** images, containers, ports.

1. Install **Docker Desktop**: https://www.docker.com/products/docker-desktop (on Windows enable WSL 2 when asked).
2. Read the `Dockerfile` – every line has a comment.
3. Build and run:
   ```bash
   docker build -t taskboard .            # make an image called "taskboard"
   docker images                          # see it in the list
   docker run -p 3000:3000 taskboard      # start a container from it
   ```
   `-p 3000:3000` means "port 3000 on my PC → port 3000 in the container".
4. Open http://localhost:3000. The **Container** box in the UI now shows the container ID instead of your PC name. That proves it runs inside Docker.
5. Stop it with `Ctrl+C`. Try `docker ps` (running containers) and `docker ps -a` (all).

✅ Checkpoint: you can explain the difference between an image and a container.

## Part 3 – Monitoring with Prometheus + Grafana (locally)

**Learn:** metrics, scraping, dashboards, docker-compose.

```bash
docker compose up --build
```
This starts **three containers** that talk to each other:

| URL | What |
|---|---|
| http://localhost:3000 | Your app |
| http://localhost:9090 | Prometheus – try typing `http_requests_total` and click *Execute* |
| http://localhost:3001 | Grafana (user `admin`, password `admin`) → Dashboards → *Task Board* → *App Overview* |

Click around the app, add tasks, then watch the Grafana graphs move (they refresh every 10 s).
Try adding an empty task via the API to see the **Errors** panel rise:
```bash
curl -X POST -H "Content-Type: application/json" -d "{}" http://localhost:3000/api/tasks
```
Stop everything with `Ctrl+C`, then `docker compose down`.

✅ Checkpoint: you can explain "the app exposes `/metrics`, Prometheus scrapes it, Grafana graphs it".

## Part 4 – Put the code on GitHub

1. Create a free account at https://github.com and a **new repository** (e.g. `azure-taskboard`). Don't add a README there.
2. In this folder:
   ```bash
   git init
   git add .
   git commit -m "First version of task board"
   git branch -M main
   git remote add origin https://github.com/<your-username>/azure-taskboard.git
   git push -u origin main
   ```
3. Open the **Actions** tab on GitHub. The pipeline starts automatically. The **Test** job will pass ✅, the **Deploy** job will fail ❌. That is expected because Azure isn't set up yet.

## Part 5 – Create the Azure resources (one time)

**Learn:** resource groups, registries, Container Apps, service principals.

1. Get free credit: **Azure for Students** at https://azure.microsoft.com/free/students (sign in with your university email, no credit card needed).
2. Open **Azure Cloud Shell**: https://shell.azure.com → choose **Bash**. (It already has the `az` command and you're already logged in.)
3. Get your code into Cloud Shell and run the setup script:
   ```bash
   git clone https://github.com/<your-username>/azure-taskboard.git
   cd azure-taskboard
   bash infra/setup.sh
   ```
   It takes 5–10 minutes. Read the script while it runs – each step is commented.
   If you get a "RequestDisallowedByAzure" region error, list your allowed regions with
   `az policy assignment list --query "[].parameters.listOfAllowedLocations.value" -o tsv`
   and change `LOCATION=` at the top of the script.
4. At the end it prints:
   - your **Container App URL** (a Microsoft sample page until the pipeline deploys your app)
   - a block of JSON for `AZURE_CREDENTIALS`

> If the service-principal step fails with "insufficient privileges", your university's Azure directory blocks it. Ask your lecturer/IT, or create the service principal in the Azure Portal under *Microsoft Entra ID → App registrations*.

## Part 6 – Connect GitHub Actions to Azure (CD)

1. GitHub repo → **Settings → Secrets and variables → Actions**.
2. **Secrets** tab → *New repository secret* → name `AZURE_CREDENTIALS`, paste the JSON.
   (Secrets are encrypted; never commit passwords into code.)
3. **Settings → Environments → New environment** → name it `production` (optional: add yourself as a required reviewer to approve each deploy).
4. Run the pipeline once (Actions → CI/CD → Run workflow). The image is pushed to **Packages** on your GitHub profile. Open the package → *Package settings* → *Change visibility* → **Public**, so Azure can download it, then run the workflow again.
5. Read `.github/workflows/ci-cd.yml` – each step is commented.

## Part 7 – See CI/CD in action

1. Change something visible, e.g. the subtitle in `src/public/index.html`.
2. ```bash
   git add . && git commit -m "Change subtitle" && git push
   ```
3. Watch **Actions** tab: Test ✅ → Build, push and deploy ✅ (~3–5 min).
4. Refresh your Azure URL: you see the new subtitle, and **Version** shows the Git commit ID, **Environment** shows `azure-production`.
5. Break a test on purpose (e.g. change `'ok'` to `'okay'` in `test/app.test.js`) and push. The pipeline stops at **Test** and nothing broken is deployed. That's the point of CI! Then fix it.

## Part 8 – Monitor the Azure app in Grafana

1. Open `monitoring/prometheus.yml`, uncomment the `task-board-azure` job, put your Azure host name (without `https://`).
2. `docker compose up` again. Grafana now shows both `task-board-local` and `task-board-azure`.
3. Also look at **Azure Portal → your Container App → Monitoring → Metrics / Log stream** to see Azure's built-in monitoring.

> Going further: Azure offers **Azure Managed Grafana** (a hosted Grafana). It costs money beyond the free trial, so running Grafana locally is the cheapest way to learn.

## Part 9 – Clean up (save your credit!)

```bash
bash infra/cleanup.sh
```
Container Apps with `min-replicas 0` cost almost nothing when idle, and GitHub Container Registry is free for public images, but delete everything when your project is marked.

---

## What to say in your presentation / viva

- **Why Docker?** "It runs the same everywhere: my laptop, GitHub's runner and Azure."
- **Why CI/CD?** "Every push is tested automatically; only passing code reaches production, with no manual steps."
- **Why monitoring?** "You can't fix what you can't see. Grafana shows traffic, latency, errors and memory."
- **Security points:** container runs as non-root user, secrets stored in GitHub Secrets, service principal limited to one resource group.
- **Scaling:** Container Apps can scale from 0 to N replicas automatically (`--max-replicas`).

## Troubleshooting

| Problem | Fix |
|---|---|
| `port is already allocated` | Something else uses port 3000; stop it or use `-p 3005:3000` |
| Deploy fails with "Authentication failed when pulling" | Make the ghcr.io package **Public** (Part 6 step 4) |
| Deploy job: login failed | `AZURE_CREDENTIALS` JSON pasted wrong, so copy it again including `{ }` |
| Azure URL shows "Stream timeout" first time | `min-replicas 0` means the app sleeps; first request wakes it (~10 s) |
| Grafana shows "No data" | Wait 30 s, click around the app, and check Prometheus → *Status → Targets* is UP |
