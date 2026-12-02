data "aws_iam_roles" "academy_cluster" {
  name_regex = ".*LabEksClusterRole.*"
}

data "aws_iam_roles" "academy_node" {
  name_regex = ".*LabEksNodeRole.*"
}

resource "aws_eks_cluster" "trackr" {
  name     = local.name
  version  = var.kubernetes_version
  role_arn = one(data.aws_iam_roles.academy_cluster.arns)

  vpc_config {
    subnet_ids              = module.vpc.private_subnets
    endpoint_private_access = true
    endpoint_public_access  = true
    public_access_cidrs     = var.api_allowed_cidrs
  }

  access_config {
    authentication_mode                         = "API_AND_CONFIG_MAP"
    bootstrap_cluster_creator_admin_permissions = true
  }

  upgrade_policy {
    support_type = "STANDARD"
  }

  enabled_cluster_log_types = [
    "api",
    "audit",
    "authenticator"
  ]
}

resource "aws_eks_node_group" "trackr" {
  cluster_name    = aws_eks_cluster.trackr.name
  node_group_name = "trackr-workers"
  node_role_arn   = one(data.aws_iam_roles.academy_node.arns)

  subnet_ids     = module.vpc.private_subnets
  instance_types = var.node_instance_types
  ami_type       = "AL2023_x86_64_STANDARD"
  capacity_type  = "ON_DEMAND"
  disk_size      = 20

  scaling_config {
    desired_size = 2
    min_size     = 2
    max_size     = 2
  }

  update_config {
    max_unavailable = 1
  }

  depends_on = [module.vpc]
}

resource "aws_cloudwatch_log_group" "eks" {
  name              = "/aws/eks/${local.name}/cluster"
  retention_in_days = 7
}
