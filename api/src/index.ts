import { app } from './app';
import { config } from './config';

const server = Bun.serve({ hostname: config.HOST, port: config.PORT, fetch: app.fetch, idleTimeout: 30, maxRequestBodySize: 128 * 1024 });
console.log(`Yonwa API listening on http://${server.hostname}:${server.port}`);
