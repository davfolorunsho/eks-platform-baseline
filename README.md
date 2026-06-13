# eks-platform-baseline

A production-ready AWS EKS cluster baseline using Terraform, with battle-tested add-ons and CI/CD pipeline configuration. Designed for teams managing multi-environment Kubernetes workloads on AWS.

## Architecture Overview

```
┌─────────────────────────────────────────────────────────────┐
│                        AWS Account                          │
│  ┌─────────────────────────────────────────────────────┐   │
│  │                    VPC (3 AZs)                       │   │
│  │  ┌──────────────┐  ┌──────────────┐  ┌──────────┐  │   │
│  │  │ Private Sub  │  │ Private Sub  │  │  Public  │  │   │
│  │  │   (EKS)      │  │   (EKS)      │  │   Sub    │  │   │
│  │  └──────┬───────┘  └──────┬───────┘  └────┬─────┘  │   │
│  │         └─────────────────┴───────────────┘        │   │
│  │                      EKS Cluster                    │   │
│  │   ┌──────────────────────────────────────────────┐  │   │
│  │   │  Add-ons: ALB Controller | External-DNS      │  │   │
│  │   │  Cert-Manager | Datadog Agent | Reloader     │  │   │
│  │   └──────────────────────────────────────────────┘  │   │
│  └─────────────────────────────────────────────────────┘   │
└─────────────────────────────────────────────────────────────┘
```

## Features

- **EKS Cluster** — Managed node groups with auto-scaling, Bottlerocket or AL2023 AMI support
- **Networking** — VPC with private/public subnets across 3 AZs, VPC flow logs enabled
- **AWS Load Balancer Controller** — Ingress via ALB, integrated with ACM certificates
- **External-DNS** — Automatic Route53 record management for services and ingresses
- **Cert-Manager** — Automated TLS certificate lifecycle via Let's Encrypt or private CA
- **Datadog Agent** — Full observability: metrics, logs, APM, process monitoring
- **Reloader** — Automatic pod restarts on ConfigMap/Secret changes
- **WAF Integration** — Optional WAF WebACL association with ALB

## Prerequisites

| Tool | Minimum Version |
|------|----------------|
| Terraform | `>= 1.6` |
| Terragrunt | `>= 0.55` |
| AWS CLI | `>= 2.x` |
| kubectl | `>= 1.28` |
| Helm | `>= 3.12` |

## Quick Start

```bash
# 1. Clone the repo
git clone https://github.com/<your-org>/eks-platform-baseline.git
cd eks-platform-baseline

# 2. Configure your environment
cp terraform/environments/prod/terraform.tfvars.example \
   terraform/environments/prod/terraform.tfvars

# Edit terraform.tfvars with your values
vim terraform/environments/prod/terraform.tfvars

# 3. Deploy
cd terraform/environments/prod
terraform init
terraform plan -out=tfplan
terraform apply tfplan

# 4. Update kubeconfig
aws eks update-kubeconfig \
  --region eu-west-1 \
  --name <cluster-name>

# 5. Verify add-ons
kubectl get pods -n kube-system
kubectl get pods -n datadog
kubectl get pods -n cert-manager
```

## Directory Structure

```
eks-platform-baseline/
├── terraform/
│   ├── modules/
│   │   ├── eks/          # EKS cluster + node groups
│   │   ├── vpc/          # VPC, subnets, flow logs
│   │   └── addons/       # Helm-managed add-ons
│   └── environments/
│       └── prod/         # Environment-specific config
├── scripts/
│   ├── bootstrap.sh      # Initial cluster setup
│   └── health-check.sh   # Post-deploy verification
├── .github/
│   └── workflows/
│       └── terraform-ci.yml
└── README.md
```

## Add-on Versions (Tested)

| Add-on | Chart Version | App Version |
|--------|--------------|-------------|
| AWS Load Balancer Controller | `1.8.1` | `v2.8.1` |
| External-DNS | `1.14.4` | `0.14.1` |
| Cert-Manager | `v1.15.1` | `v1.15.1` |
| Datadog Agent | `3.68.0` | `7.x` |
| Reloader | `1.0.115` | `v1.0.115` |

## WAF Configuration

The baseline supports an optional WAF WebACL with the following managed rule groups:

- `AWSManagedRulesCommonRuleSet`
- `AWSManagedRulesSQLiRuleSet`
- `AWSManagedRulesKnownBadInputsRuleSet`
- Custom rate-based rules (configurable threshold)
- Bot control with Googlebot exclusion pattern

See [`terraform/modules/addons/waf.tf`](terraform/modules/addons/waf.tf) for full configuration.

## Security Considerations

- Node groups run in private subnets only
- IRSA (IAM Roles for Service Accounts) used for all add-on AWS permissions
- No public API endpoint by default (configure `cluster_endpoint_public_access = true` for dev)
- VPC flow logs enabled on all subnets
- Secrets managed via AWS Secrets Manager + External Secrets Operator (optional)

## Contributing

1. Branch from `main` using `feature/`, `fix/`, or `chore/` prefix
2. Run `terraform fmt` and `terraform validate` before opening a PR
3. CI will run `tflint` and `checkov` on all changed modules

## License

MIT
