resource "local_file" "prometheus_values" {
  filename = var.output_path
  content  = <<-YAML
    grafana:
      service:
        type: ClusterIP
    prometheus:
      prometheusSpec:
        serviceMonitorSelectorNilUsesHelmValues: false
        serviceMonitorNamespaceSelector:
          matchNames:
            - monitoring
            - tenant-a
            - tenant-b
    alertmanager:
      service:
        type: ClusterIP
  YAML
}
