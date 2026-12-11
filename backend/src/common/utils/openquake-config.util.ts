import { ConfigService } from '@nestjs/config';

export function resolveOpenQuakeBaseUrl(configService?: ConfigService): string {
  return (
    configService?.get<string>('OPENQUAKE_SERVICE_URL') ||
    process.env.OPENQUAKE_MICROSERVICE_URL ||
    process.env.OPENQUAKE_SERVICE_URL ||
    'http://localhost:8000'
  );
}
