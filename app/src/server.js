const http = require('node:http');
const { createHandler } = require('./app');

const port = Number(process.env.PORT) || 3000;
const version = process.env.APP_VERSION || 'dev';

const server = http.createServer(createHandler(version));
server.listen(port, () => console.log(`backend-app ${version} listening on ${port}`));

process.on('SIGTERM', () => server.close(() => process.exit(0)));
