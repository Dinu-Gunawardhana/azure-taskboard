const { createApp } = require('./app');

const port = process.env.PORT || 3000;
const server = createApp().listen(port, () => {
  console.log(`App listening on http://localhost:${port}`);
});

// Docker sends SIGTERM when stopping a container; close cleanly
process.on('SIGTERM', () => server.close(() => process.exit(0)));
