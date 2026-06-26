import { Body, Controller, Get, Header, HttpException, HttpStatus, Post, Res } from '@nestjs/common';
import { Response } from 'express';

import {
  allocateMemory,
  faultInjectionEnabled,
  getFaultState,
  resetFaults,
  setErrorRate,
  setLatency,
} from './observability/fault-injection';
import { logApplicationEvent } from './observability/json-logger';
import { observeDbQuery, renderMetrics } from './observability/metrics';
import { PrismaService } from './prisma/prisma.service';

@Controller()
export class AppController {
  constructor(private readonly prisma: PrismaService) {}

  @Get()
  root(): string {
    return 'Health check ok!';
  }

  @Get('health')
  health() {
    return {
      status: 'ok',
      service: 'ecommerce-api',
      ts: new Date().toISOString(),
    };
  }

  @Get('ready')
  async ready(@Res({ passthrough: true }) response: Response) {
    try {
      await observeDbQuery(() => this.prisma.$queryRaw`SELECT 1`);
      return {
        status: 'ready',
        database: 'ok',
        ts: new Date().toISOString(),
      };
    } catch (error) {
      response.status(HttpStatus.SERVICE_UNAVAILABLE);
      logApplicationEvent('ERROR', error instanceof Error ? error.message : error);
      return {
        status: 'not_ready',
        database: 'unavailable',
        ts: new Date().toISOString(),
      };
    }
  }

  @Get('metrics')
  @Header('Content-Type', 'text/plain; version=0.0.4; charset=utf-8')
  async metrics() {
    return renderMetrics();
  }

  @Post('debug/fault/latency')
  setLatencyFault(@Body('latency_ms') latencyMs?: number, @Body('ms') ms?: number) {
    this.assertFaultInjectionEnabled();
    setLatency(Number(latencyMs ?? ms ?? 0));
    return getFaultState();
  }

  @Post('debug/fault/error-rate')
  setErrorRateFault(@Body('error_rate') errorRate?: number, @Body('rate') rate?: number) {
    this.assertFaultInjectionEnabled();
    setErrorRate(Number(errorRate ?? rate ?? 0));
    return getFaultState();
  }

  @Post('debug/fault/memory')
  setMemoryFault(@Body('megabytes') megabytes?: number, @Body('mb') mb?: number) {
    this.assertFaultInjectionEnabled();
    allocateMemory(Number(megabytes ?? mb ?? 64));
    return getFaultState();
  }

  @Post('debug/fault/reset')
  resetFault() {
    this.assertFaultInjectionEnabled();
    resetFaults();
    return getFaultState();
  }

  private assertFaultInjectionEnabled() {
    if (!faultInjectionEnabled()) {
      throw new HttpException('Fault injection is disabled', HttpStatus.NOT_FOUND);
    }
  }
}
