# Trackr — AWS Academy Deployment

## Infrastructure

- Region: us-east-1
- Infrastructure as Code: Terraform
- Kubernetes: Amazon EKS 1.35
- Workers: 2 x t3.medium
- Database: Amazon RDS PostgreSQL 16
- Container Registry: Amazon ECR
- Networking: VPC, 6 subnets, NAT Gateway
- Secrets: AWS Secrets Manager and Kubernetes Secrets
- Application deployment: Helm

## AWS Academy Adaptations

- Dedicated Terraform environment: terraform/envs/academy
- Existing Academy IAM roles reused
- Native Terraform EKS resources
- Local Terraform state
- GitHub OIDC disabled in the Academy environment
- Manual image promotion from GHCR to ECR
- Temporary monitoring storage instead of EBS volumes
- RDS used instead of an in-cluster PostgreSQL StatefulSet
- Application access through kubectl port-forward

## Observability

- Metrics Server
- Horizontal Pod Autoscaler
- Prometheus
- Grafana
- Alertmanager
- Grafana Alloy
- Loki: filesystem issue identified; correction pending validation
- Custom Trackr dashboard
- Custom Prometheus alerting rules

## Validation Results

- Terraform apply: 35 resources created
- Terraform plan after deployment: no changes
- EKS: 2 Ready worker nodes
- RDS: available and private
- ECR: backend and frontend images published
- Trackr: 2 backend and 2 frontend replicas running
- HPA: CPU metrics available
- Helm local compatibility: validated by lint and template rendering

## Limitations

This environment is intended for a temporary demonstration.

Monitoring data is not persistent.
Secret synchronization and ECR image promotion are manual.
GitHub-to-AWS deployment is not automated.
Loki readiness and end-to-end log ingestion require final verification.

## Cleanup

Remove Kubernetes workloads before destroying the infrastructure.

Run Terraform destroy from terraform/envs/academy using
academy.local.tfvars.

Verify that no chargeable project resources remain.

Never commit AWS credentials, Terraform state or local variable files.
