const express = require('express');
const path = require('path');
const os = require('os');
const client = require('prom-client');
const rateLimit = require('express-rate-limit');

const MAX_TASKS = 100;

function createApp(options = {}) {
  const app = express();
  app.set('trust proxy', 1); // Azure sits behind a proxy; needed for per-client rate limits
  app.use(express.json());

  // Limit how often one client can add, change or delete tasks
  const writeLimiter = rateLimit({
    windowMs: 60 * 1000,
    limit: options.rateLimitMax ?? Number(process.env.RATE_LIMIT_MAX || 30),
    standardHeaders: 'draft-7',
    legacyHeaders: false,
    message: { error: 'too many requests, try again in a minute' },
  });

  // Prometheus metrics
  const register = new client.Registry();
  client.collectDefaultMetrics({ register });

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

  app.use((req, res, next) => {
    // Don't count monitoring traffic, only real users
    if (req.path === '/metrics' || req.path === '/health') return next();
    const end = httpDuration.startTimer();
    res.on('finish', () => {
      const route = req.route ? req.baseUrl + req.route.path : 'static';
      const labels = { method: req.method, route, status: res.statusCode };
      httpRequests.inc(labels);
      end(labels);
    });
    next();
  });

  // Tasks are kept in memory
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
  ['Set up the project', 'Write the API', 'Deploy to Azure', 'Add monitoring']
    .forEach(addTask);

  app.get('/api/tasks', (req, res) => res.json(tasks));

  app.post('/api/tasks', writeLimiter, (req, res) => {
    const title = (req.body && typeof req.body.title === 'string') ? req.body.title.trim() : '';
    if (!title || title.length > 200) {
      return res.status(400).json({ error: 'title is required (max 200 characters)' });
    }
    if (tasks.length >= MAX_TASKS) {
      return res.status(400).json({ error: `task limit reached (${MAX_TASKS})` });
    }
    res.status(201).json(addTask(title));
  });

  app.patch('/api/tasks/:id', writeLimiter, (req, res) => {
    const task = tasks.find((t) => t.id === Number(req.params.id));
    if (!task) return res.status(404).json({ error: 'task not found' });
    task.done = !task.done;
    updateGauge();
    res.json(task);
  });

  app.delete('/api/tasks/:id', writeLimiter, (req, res) => {
    const i = tasks.findIndex((t) => t.id === Number(req.params.id));
    if (i === -1) return res.status(404).json({ error: 'task not found' });
    tasks.splice(i, 1);
    updateGauge();
    res.status(204).end();
  });

  const startedAt = Date.now();
  app.get('/api/info', (req, res) => {
    res.json({
      version: process.env.APP_VERSION || 'local-dev',
      environment: process.env.APP_ENV || 'local',
      hostname: os.hostname(),
      node: process.version,
      uptimeSeconds: Math.round((Date.now() - startedAt) / 1000),
    });
  });

  app.get('/health', (req, res) => res.json({ status: 'ok' }));

  app.get('/metrics', async (req, res) => {
    res.set('Content-Type', register.contentType);
    res.end(await register.metrics());
  });

  app.use(express.static(path.join(__dirname, 'public')));
  return app;
}

module.exports = { createApp };
