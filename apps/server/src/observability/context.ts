export const SERVICE_NAME = process.env.SERVICE_NAME || 'ecommerce-api';
export const K8S_NAMESPACE = process.env.K8S_NAMESPACE || 'local';
export const TENANT_NAME = process.env.TENANT_NAME || K8S_NAMESPACE;
export const CDO_TENANT_ID =
  process.env.CDO_TENANT_ID || '6c8b4b2b-4d45-4209-a1b4-4b532d56a31c';
export const DEPLOYMENT_NAME = process.env.K8S_DEPLOYMENT || 'ecommerce-api';

export function baseLabels() {
  return {
    service: SERVICE_NAME,
    namespace: K8S_NAMESPACE,
    tenant: TENANT_NAME,
  };
}
