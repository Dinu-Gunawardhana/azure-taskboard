// The web application itself. It is kept separate from server.js so the
// tests can load the app without opening a network port.
const express = require('express');
const path = require('path');
const os = require('os');
const client = require('prom-client');

function createApp() {
  const app = express();
  app.use(express.json());

  // ---------- Monitoring (Prometheus metrics, shown in Grafana) ----------
  const register = new client.Registry();
  client.collectDefaultMetrics({ register }); // CPU, memory, event loop...

  const httpRequests = new client.Counter({
    name: 'http_requests_total',
    help: 'Number of HTTP requests',
    labelNames: ['method', 'route', 'status'],
    registers: [register],
  });
  const httpDuration = new client.Histogram({
    name: 'http_request_duration_seconds',
    help: 'How long HTTP requests take',
    labelNames: ['method', 'route', 'status'],
    buckets: [0.005, 0.01, 0.05, 0.1, 0.5, 1, 2],
    registers: [register],
  });
  const tasksGauge = new client.Gauge({
    name: 'tasks_total',
    help: 'Number of tasks on the board',
    labelNames: ['done'],
    registers: [register],
  });

  // Measure every request
  app.use((req, res, next) => {
    const end = httpDuration.startTimer();
    res.on('finish', () => {
      const route = req.route ? req.baseUrl + req.route.path : 'static';
      const labels = { method: req.method, route, status: res.statusCode };
      httpRequests.inc(labels);
      end(labels);
    });
    next();
  });

  // ---------- A tiny in-memory task board (our "business logic") ----------
  let nextId = 1;
  const tasks = [];
  const updateGauge = () => {
    tasksGauge.set({ done: 'true' }, tasks.filter((t) => t.done).length);
    tasksGauge.set({ done: 'false' }, tasks.filter((t) => !t.done).length);
  };
  const addTask = (title) => {
    const task = { id: nextId++, title, done: false, createdAt: new Date().toISOString() };
    tasks.push(task);
    updateGauge();
    return task;
  };
  ['Learn what Docker is', 'Push code to GitHub', 'Deploy to Azure', 'Watch metrics in Grafana']
    .forEach(addTask);

  app.get('/api/tasks', (req, res) => res.json(tasks));

  app.post('/api/tasks', (req, res) => {
    const title = (req.body && typeof req.body.title === 'string') ? req.body.title.trim() : '';
    if (!title || title.length > 200) {
      return res.status(400).json({ error: 'title is required (max 200 characters)' });
    }
    res.status(201).json(addTask(title));
  });

  app.patch('/api/tasks/:id', (req, res) => {
    const task = tasks.find((t) => t.id === Number(req.params.id));
    if (!task) return res.status(404).json({ error: 'task not found' });
    task.done = !task.done;
    updateGauge();
    res.json(task);
  });

  app.delete('/api/tasks/:id', (req, res) => {
    const i = tasks.findIndex((t) => t.id === Number(req.params.id));
    if (i === -1) return res.status(404).json({ error: 'task not found' });
    tasks.splice(i, 1);
    updateGauge();
    res.status(204).end();
  });

  // Info shown in the UI header, so you can see WHERE the app is running
  const startedAt = Date.now();
  app.get('/api/info', (req, res) => {
    res.json({
      version: process.env.APP_VERSION || 'local-dev',
      environment: process.env.APP_ENV || 'local',
      hostname: os.hostname(), // inside Docker this is the container id
      node: process.version,
      uptimeSeconds: Math.round((Date.now() - startedAt) / 1000),
    });
  });

  // Health check: Azure and Docker call this to know the app is alive
  app.get('/health', (req, res) => res.json({ status: 'ok' }));

  // Prometheus scrapes this endpoint
  app.get('/metrics', async (req, res) => {
    res.set('Content-Type', register.contentType);
    res.end(await register.metrics());
  });

  app.use(express.static(path.join(__dirname, 'public')));
  return app;
}

module.exports = { createApp };
