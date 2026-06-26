import { NextFunction, Request, Response } from 'express';

import { logApplicationEvent } from './json-logger';

type FaultState = {
  latencyMs: number;
  errorRate: number;
  memoryPressureEnabled: boolean;
  memoryBuffers: Buffer[];
};

const state: FaultState = {
  latencyMs: Number(process.env.LATENCY_MS || 0),
  errorRate: Number(process.env.ERROR_RATE || 0),
  memoryPressureEnabled: process.env.MEMORY_PRESSURE_ENABLED === 'true',
  memoryBuffers: [],
};

export function faultInjectionEnabled(): boolean {
  return process.env.ENABLE_FAULT_INJECTION === 'true';
}

export function getFaultState() {
  return {
    latencyMs: state.latencyMs,
    errorRate: state.errorRate,
    memoryPressureEnabled: state.memoryPressureEnabled,
    memoryAllocatedMb: state.memoryBuffers.reduce((total, buffer) => total + buffer.byteLength, 0) / 1024 / 1024,
  };
}

export function setLatency(ms: number) {
  state.latencyMs = Math.max(0, Math.min(ms, 30_000));
}

export function setErrorRate(rate: number) {
  state.errorRate = Math.max(0, Math.min(rate, 1));
}

export function allocateMemory(megabytes: number) {
  const safeMegabytes = Math.max(1, Math.min(megabytes, 256));
  state.memoryPressureEnabled = true;
  state.memoryBuffers.push(Buffer.alloc(safeMegabytes * 1024 * 1024, 'x'));
}

export function resetFaults() {
  state.latencyMs = Number(process.env.LATENCY_MS || 0);
  state.errorRate = Number(process.env.ERROR_RATE || 0);
  state.memoryPressureEnabled = false;
  state.memoryBuffers = [];
}

export async function faultInjectionMiddleware(req: Request, res: Response, next: NextFunction) {
  if (!faultInjectionEnabled() || shouldSkip(req.path)) {
    next();
    return;
  }

  if (state.latencyMs > 0) {
    await new Promise((resolve) => setTimeout(resolve, state.latencyMs));
  }

  if (state.errorRate > 0 && Math.random() < state.errorRate) {
    logApplicationEvent('ERROR', `Injected error-rate fault at ${state.errorRate}`, getCorrelationId(req), {
      fault_type: 'error_rate',
    });
    res.status(503).json({ error: 'Injected fault' });
    return;
  }

  next();
}

function shouldSkip(path: string): boolean {
  return (
    path.includes('/metrics') ||
    path.includes('/health') ||
    path.includes('/ready') ||
    path.includes('/debug/fault')
  );
}

function getCorrelationId(req: Request): string {
  return req.header('x-correlation-id') || '';
}
