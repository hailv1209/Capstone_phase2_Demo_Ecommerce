import { CDO_TENANT_ID, DEPLOYMENT_NAME, K8S_NAMESPACE, SERVICE_NAME } from './context';

const REDACTIONS: RegExp[] = [
  /postgres(?:ql)?:\/\/[^\s"']+/gi,
  /(password|passwd|pwd|token|authorization|secret|api[_-]?key)=([^&\s"']+)/gi,
  /bearer\s+[a-z0-9._~+/=-]+/gi,
  /[A-Z0-9._%+-]+@[A-Z0-9.-]+\.[A-Z]{2,}/gi,
];

export function scrub(value: unknown): string {
  let text = typeof value === 'string' ? value : JSON.stringify(value);

  if (!text) {
    return '';
  }

  for (const pattern of REDACTIONS) {
    text = text.replace(pattern, (match, key) => {
      if (key) {
        return `${key}=<redacted>`;
      }
      return '<redacted>';
    });
  }

  return text;
}

export function logApplicationEvent(
  level: 'INFO' | 'WARN' | 'ERROR',
  value: unknown,
  correlationId = '',
  extraLabels: Record<string, string> = {},
) {
  const payload = {
    ts: new Date().toISOString(),
    tenant_id: CDO_TENANT_ID,
    service: SERVICE_NAME,
    signal_name: 'application_log_event',
    value: scrub(value),
    labels: {
      system: 'ECOMMERCE',
      namespace: K8S_NAMESPACE,
      deployment: DEPLOYMENT_NAME,
      pod_name: process.env.HOSTNAME || '',
      level,
      ...extraLabels,
    },
    correlation_id: correlationId,
  };

  const line = JSON.stringify(payload);
  if (level === 'ERROR') {
    console.error(line);
    return;
  }
  console.log(line);
}
