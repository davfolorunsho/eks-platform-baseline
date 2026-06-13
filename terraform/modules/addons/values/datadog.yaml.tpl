datadog:
  clusterName: ${cluster_name}
  env: ${env}

  logs:
    enabled: true
    containerCollectAll: true

  apm:
    portEnabled: true

  processAgent:
    enabled: true
    processCollection: true

  systemProbe:
    enabled: true

  networkMonitoring:
    enabled: true

  kubelet:
    tlsVerify: false

  tags:
    - "env:${env}"
    - "cluster:${cluster_name}"
    - "managed-by:terraform"

clusterAgent:
  enabled: true
  replicas: 2
  metricsProvider:
    enabled: true

agents:
  tolerations:
    - operator: Exists

  updateStrategy:
    type: RollingUpdate
    rollingUpdate:
      maxUnavailable: "10%"
