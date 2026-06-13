################################################################################
# Production Environment
################################################################################

terraform {
  required_version = ">= 1.6"

  backend "s3" {
    # Configure via backend.hcl or CLI flags
    # terraform init -backend-config=backend.hcl
  }

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
    helm = {
      source  = "hashicorp/helm"
      version = "~> 2.13"
    }
    kubernetes = {
      source  = "hashicorp/kubernetes"
      version = "~> 2.30"
    }
  }
}

provider "aws" {
  region = var.aws_region

  default_tags {
    tags = local.common_tags
  }
}

data "aws_eks_cluster_auth" "this" {
  name = module.eks.cluster_name
}

provider "kubernetes" {
  host                   = module.eks.cluster_endpoint
  cluster_ca_certificate = base64decode(module.eks.cluster_certificate_authority_data)
  token                  = data.aws_eks_cluster_auth.this.token
}

provider "helm" {
  kubernetes {
    host                   = module.eks.cluster_endpoint
    cluster_ca_certificate = base64decode(module.eks.cluster_certificate_authority_data)
    token                  = data.aws_eks_cluster_auth.this.token
  }
}

locals {
  common_tags = {
    Environment   = "prod"
    ManagedBy     = "terraform"
    Project       = var.project_name
    CostCenter    = var.cost_center
  }
}

################################################################################
# VPC
################################################################################

module "vpc" {
  source = "../../modules/vpc"

  name             = "${var.project_name}-prod"
  cidr             = var.vpc_cidr
  azs              = var.availability_zones
  private_subnets  = var.private_subnet_cidrs
  public_subnets   = var.public_subnet_cidrs

  enable_nat_gateway   = true
  single_nat_gateway   = false  # HA: one NAT per AZ in prod
  enable_dns_hostnames = true
  enable_dns_support   = true
  enable_flow_log      = true

  # Required tags for EKS subnet discovery
  private_subnet_tags = {
    "kubernetes.io/role/internal-elb"             = "1"
    "kubernetes.io/cluster/${var.cluster_name}"   = "shared"
  }

  public_subnet_tags = {
    "kubernetes.io/role/elb"                      = "1"
    "kubernetes.io/cluster/${var.cluster_name}"   = "shared"
  }

  tags = local.common_tags
}

################################################################################
# EKS
################################################################################

module "eks" {
  source = "../../modules/eks"

  cluster_name    = var.cluster_name
  cluster_version = var.kubernetes_version

  vpc_id             = module.vpc.vpc_id
  subnet_ids         = module.vpc.private_subnets
  private_subnet_ids = module.vpc.private_subnets

  cluster_endpoint_public_access = false
  kms_key_arn                    = aws_kms_key.eks.arn

  node_groups = {
    system = {
      ami_type       = "AL2023_x86_64_STANDARD"
      instance_types = ["m6i.xlarge"]
      capacity_type  = "ON_DEMAND"
      desired_size   = 3
      min_size       = 3
      max_size       = 6
      labels = {
        role = "system"
      }
      taints = []
    }

    workload = {
      ami_type       = "AL2023_x86_64_STANDARD"
      instance_types = ["m6i.2xlarge", "m6a.2xlarge"]
      capacity_type  = "ON_DEMAND"
      desired_size   = 3
      min_size       = 3
      max_size       = 20
      labels = {
        role = "workload"
      }
      taints = []
    }

    spot = {
      ami_type       = "AL2023_x86_64_STANDARD"
      instance_types = ["m6i.xlarge", "m6a.xlarge", "m5.xlarge"]
      capacity_type  = "SPOT"
      desired_size   = 0
      min_size       = 0
      max_size       = 10
      labels = {
        role = "spot"
      }
      taints = [{
        key    = "spot"
        value  = "true"
        effect = "NO_SCHEDULE"
      }]
    }
  }

  tags = local.common_tags
}

################################################################################
# Add-ons
################################################################################

module "addons" {
  source = "../../modules/addons"

  cluster_name      = module.eks.cluster_name
  environment       = "prod"
  oidc_provider_arn = module.eks.oidc_provider_arn
  oidc_provider_url = module.eks.oidc_provider_url

  datadog_api_key = var.datadog_api_key
  datadog_app_key = var.datadog_app_key

  tags = local.common_tags
}

################################################################################
# KMS — EKS Secrets Encryption
################################################################################

resource "aws_kms_key" "eks" {
  description             = "KMS key for EKS secrets encryption - ${var.cluster_name}"
  deletion_window_in_days = 30
  enable_key_rotation     = true
  tags                    = local.common_tags
}

resource "aws_kms_alias" "eks" {
  name          = "alias/${var.cluster_name}-eks"
  target_key_id = aws_kms_key.eks.key_id
}
