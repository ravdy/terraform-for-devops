terraform {
  required_version = "~> 1.17"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.75"
    }
    kubernetes = {
      source  = "hashicorp/kubernetes"
      version = "~> 3.6"
    }
    helm = {
      source  = "hashicorp/helm"
      version = "~> 3.3"
    }
    time = {
      source  = "hashicorp/time"
      version = "~> 0.14"
    }
  }

  # terraform init -backend-config=envs/dev.backend.hcl
  backend "s3" {
    encrypt      = true
    use_lockfile = true
  }
}

# Read the outputs that the infra configuration saved.
data "terraform_remote_state" "infra" {
  backend = "s3"

  config = {
    bucket = var.state_bucket
    key    = "${var.environment}/infra.tfstate"
    region = var.region
  }
}

locals {
  infra = data.terraform_remote_state.infra.outputs
}

provider "aws" {
  region = var.region

  default_tags {
    tags = {
      Project     = "tfcourse"
      Environment = var.environment
      ManagedBy   = "terraform"
    }
  }
}

data "aws_eks_cluster" "this" {
  name = local.infra.cluster_name
}

locals {
  cluster_ca = base64decode(data.aws_eks_cluster.this.certificate_authority[0].data)

  # Ask the AWS CLI for a fresh token on every run, so none is stored in state.
  eks_auth = {
    api_version = "client.authentication.k8s.io/v1beta1"
    command     = "aws"
    args        = ["eks", "get-token", "--cluster-name", local.infra.cluster_name, "--region", var.region]
  }
}

provider "kubernetes" {
  host                   = data.aws_eks_cluster.this.endpoint
  cluster_ca_certificate = local.cluster_ca

  exec {
    api_version = local.eks_auth.api_version
    command     = local.eks_auth.command
    args        = local.eks_auth.args
  }
}

provider "helm" {
  kubernetes = {
    host                   = data.aws_eks_cluster.this.endpoint
    cluster_ca_certificate = local.cluster_ca
    exec                   = local.eks_auth
  }
}
