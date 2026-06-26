import { randomUUID } from 'crypto';

const SIGNALS = new Set([
  'service_error_rate',
  'service_latency_p95',
  'container_resource_usage',
  'application_log_event',
  'distributed_trace_error_event',
]);

type Args = Record<string, string>;

function parseArgs(argv: string[]): Args {
  const args: Args = {};
  for (let index = 0; index < argv.length; index += 1) {
    const token = argv[index];
    if (!token.startsWith('--')) continue;
    const key = token.slice(2);
    const value = argv[index + 1];
    if (!value || value.startsWith('--')) {
      args[key] = 'true';
      continue;
    }
    args[key] = value;
    index += 1;
  }
  return args;
}

const args = parseArgs(process.argv.slice(2));
const signalName = args.signal_name || args.signal || 'service_latency_p95';

if (!SIGNALS.has(signalName)) {
  console.error(`Invalid signal_name: ${signalName}`);
  console.error(`Allowed values: ${Array.from(SIGNALS).join(', ')}`);
  process.exit(1);
}

const rawValue = args.value ?? '1';
const numericValue = Number(rawValue);
const value = Number.isFinite(numericValue) && signalName !== 'application_log_event' ? numericValue : rawValue;
const tenantId = process.env.CDO_TENANT_ID || '6c8b4b2b-4d45-4209-a1b4-4b532d56a31c';

const payload = {
  correlation_id: args.correlation_id || args.correlation || `tc-${Date.now()}`,
  idempotency_key: args.idempotency_key || randomUUID(),
  dry_run_mode: args.dry_run_mode === 'true',
  telemetry_window: [
    {
      ts: new Date().toISOString(),
      tenant_id: tenantId,
      service: args.service || 'ecommerce-api',
      signal_name: signalName,
      value,
      labels: {
        system: 'ECOMMERCE',
        namespace: args.namespace || 'tenant-a',
        deployment: args.deployment || 'ecommerce-api',
      },
    },
  ],
};

console.log(JSON.stringify(payload, null, 2));
