const { createApp } = require('./app');

const port = process.env.PORT || 3000;
const server = createApp().listen(port, () => {
  console.log(`Server running on port ${port}`);
});

process.on('SIGTERM', () => server.close(() => process.exit(0)));
