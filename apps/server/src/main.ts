import { NestFactory } from '@nestjs/core';
import { RequestMethod } from '@nestjs/common';

import { AppModule } from './app.module';
import { faultInjectionMiddleware } from './observability/fault-injection';
import { metricsMiddleware } from './observability/metrics';

async function bootstrap() {
  const appOptions = { cors: true };
  const serverPort = process.env.PORT || 5001;
  const app = await NestFactory.create(AppModule, appOptions);

  app.use(metricsMiddleware);
  app.use(faultInjectionMiddleware);

  app.setGlobalPrefix('api', {
    exclude: [
      { path: 'health', method: RequestMethod.GET },
      { path: 'ready', method: RequestMethod.GET },
      { path: 'metrics', method: RequestMethod.GET },
      { path: 'debug/fault/latency', method: RequestMethod.POST },
      { path: 'debug/fault/error-rate', method: RequestMethod.POST },
      { path: 'debug/fault/memory', method: RequestMethod.POST },
      { path: 'debug/fault/reset', method: RequestMethod.POST },
    ],
  });

  await app.listen(serverPort);
}
bootstrap();
