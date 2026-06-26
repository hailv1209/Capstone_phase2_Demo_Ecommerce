import { NextFunction, Request, Response } from 'express';
import {
  collectDefaultMetrics,
  Counter,
  Histogram,
  Registry,
} from 'prom-client';

import { baseLabels } from './context';
import { logApplicationEvent } from './json-logger';

export const metricsRegistry = new Registry();

collectDefaultMetrics({
  register: metricsRegistry,
  labels: baseLabels(),
});

export const httpRequestsTotal = new Counter({
  name: 'http_requests_total',
  help: 'Total HTTP requests',
  labelNames: ['service', 'status', 'namespace', 'tenant'],
  registers: [metricsRegistry],
});

export const httpRequestDurationSeconds = new Histogram({
  name: 'http_request_duration_seconds',
  help: 'HTTP request duration in seconds',
  labelNames: ['service', 'namespace', 'tenant'],
  buckets: [0.005, 0.01, 0.025, 0.05, 0.1, 0.25, 0.5, 1, 2.5, 5, 10],
  registers: [metricsRegistry],
});

export const dbConnectionErrorsTotal = new Counter({
  name: 'db_connection_errors_total',
  help: 'Total database connection errors',
  labelNames: ['service', 'namespace', 'tenant'],
  registers: [metricsRegistry],
});

export const dbQueryDurationSeconds = new Histogram({
  name: 'db_query_duration_seconds',
  help: 'Database query duration in seconds',
  labelNames: ['service', 'namespace', 'tenant'],
  buckets: [0.005, 0.01, 0.025, 0.05, 0.1, 0.25, 0.5, 1, 2.5],
  registers: [metricsRegistry],
});

export function metricsMiddleware(req: Request, res: Response, next: NextFunction) {
  const endTimer = httpRequestDurationSeconds.startTimer(baseLabels());

  res.on('finish', () => {
    const labels = baseLabels();
    httpRequestsTotal.inc({ ...labels, status: String(res.statusCode) });
    endTimer();

    if (res.statusCode >= 500 && !req.path.includes('/metrics')) {
      logApplicationEvent('ERROR', `HTTP ${res.statusCode} ${req.method} ${req.originalUrl}`, getCorrelationId(req), {
        http_status: String(res.statusCode),
      });
    }
  });

  next();
}

export function observeDbQuery<T>(operation: () => Promise<T>): Promise<T> {
  const endTimer = dbQueryDurationSeconds.startTimer(baseLabels());
  return operation()
    .catch((error) => {
      dbConnectionErrorsTotal.inc(baseLabels());
      logApplicationEvent('ERROR', error instanceof Error ? error.message : error);
      throw error;
    })
    .finally(() => endTimer());
}

export async function renderMetrics(): Promise<string> {
  return metricsRegistry.metrics();
}

function getCorrelationId(req: Request): string {
  const header = req.header('x-correlation-id');
  return header || '';
}
