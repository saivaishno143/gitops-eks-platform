# GitOps Platform on Amazon EKS

A production-style platform for running microservices on **Amazon EKS**, with
infrastructure in **Terraform**, CI in **GitHub Actions**, and continuous delivery through
**Argo CD (GitOps)**. Metrics and alerts come from **Prometheus and Grafana**, and logs go to
**CloudWatch** through **Fluent Bit**.

> **Note:** I first built this project in 2025. The original repository was lost when my laptop failed,
> so this is a rebuild (December 2026) of the same design.

## Architecture

```mermaid
flowchart LR
    dev[Developer] -->|git push app/| gha[GitHub Actions<br/>test · build]
    gha -->|OIDC role| ecr[(Amazon ECR)]
    gha -->|commit new image tag| repo[(Git repo<br/>charts/ + gitops/)]
    argo[Argo CD] -->|watches| repo
    argo -->|helm sync| eks

    subgraph aws[AWS · multi-AZ VPC]
      subgraph eks[Amazon EKS · private subnets]
        app[sample-app<br/>Deployment · HPA · PDB]
        prom[Prometheus + Alertmanager]
        graf[Grafana]
        fb[Fluent Bit]
      end
      nat[NAT gateways] --- eks
      cw[(CloudWatch Logs)]
    end

    eks -->|pull image| ecr
    prom -->|scrape /metrics| app
    graf --> prom
    fb --> cw
```

**How a change reaches production**

1. A push to `app/` runs `app-ci`: unit tests, then a Docker build pushed to ECR with a `YYYYMMDD-<sha>` tag.
2. The workflow commits that tag into `charts/sample-app/values-dev.yaml`.
3. Argo CD auto-syncs `sample-app-dev` and rolls out with zero downtime (`maxUnavailable: 0`, readiness probes).
4. When dev looks good, run `promote-to-prod` with the same tag. It opens a PR for `values-prod.yaml`.
5. After review and merge, `sample-app-prod` is synced in Argo CD. Prod has no auto-sync, on purpose.

Rollback is a `git revert` of the tag commit. Argo CD returns the cluster to the previous state.

## Repository layout

| Path | What it is |
|---|---|
| `terraform/bootstrap` | S3 state bucket (versioned, encrypted, private) and DynamoDB lock table |
| `terraform/modules/vpc` | Multi-AZ VPC, public/private subnets, NAT per AZ (or one shared NAT for dev), EKS subnet tags |
| `terraform/modules/eks` | EKS cluster, managed node group, IRSA, core add-ons |
| `terraform/modules/ecr` | ECR repos with scan-on-push, immutable tags, lifecycle policy |
| `terraform/modules/github-oidc` | IAM role GitHub Actions assumes through OIDC (ECR push only, one repo) |
| `terraform/envs/{dev,prod}` | Per-environment stacks; dev is cheaper (2 AZs, Spot, one NAT) |
| `charts/sample-app` | Helm chart: Deployment, Service, HPA, PDB, Ingress, ServiceMonitor, PrometheusRule |
| `gitops/bootstrap/root-app.yaml` | Argo CD app-of-apps entry point |
| `gitops/apps` | Argo CD Applications for the service, one per environment |
| `gitops/platform` | Cluster add-ons: kube-prometheus-stack, Fluent Bit, ingress-nginx |
| `app/` | Small Flask service with `/health` and Prometheus `/metrics` |
| `.github/workflows` | App CI, prod promotion, Terraform checks (fmt/validate/Trivy), Helm lint |

## Design choices

- **Remote state with locking.** S3 plus DynamoDB, so two people can't apply at the same time and state is never on a laptop.
- **No long-lived AWS keys in GitHub.** CI assumes an IAM role through GitHub's OIDC provider, limited to this repo and to ECR push.
- **Nodes in private subnets only.** Public subnets hold just the load balancers and NAT gateways.
- **Dev and prod differ on purpose.** Dev uses one NAT, 2 AZs and Spot nodes to keep cost down. Prod uses a NAT per AZ, 3 AZs and On-Demand nodes so it survives an AZ outage.
- **Hardened pods.** Non-root, read-only root filesystem, all Linux capabilities dropped, seccomp `RuntimeDefault`.
- **Availability.** HPA on CPU, PodDisruptionBudget, zone topology spread, and readiness/liveness probes.
- **Alerts as code.** The PrometheusRule ships with the chart: error rate over 5%, p95 latency over 500 ms, pod restart loops.

## Run it yourself

> ⚠️ **This creates billable AWS resources** (EKS control plane, NAT gateways, EC2 nodes).
> Destroy everything when you're done (see the end of this section).

Prerequisites: AWS CLI (logged in), Terraform ≥ 1.6, kubectl, Helm.

```bash
# 1. state bucket + lock table (once per account)
cd terraform/bootstrap
terraform init && terraform apply -var="state_bucket_name=<unique-bucket-name>"

# 2. dev environment
cd ../envs/dev
terraform init -backend-config="bucket=<unique-bucket-name>"
terraform apply
$(terraform output -raw kubeconfig_command)

# 3. Argo CD
kubectl create namespace argocd
kubectl apply -n argocd -f https://raw.githubusercontent.com/argoproj/argo-cd/stable/manifests/install.yaml
kubectl create namespace monitoring
kubectl -n monitoring create secret generic grafana-admin \
  --from-literal=admin-user=admin --from-literal=admin-password='<choose-one>'

# 4. hand the cluster over to GitOps
kubectl apply -n argocd -f gitops/bootstrap/root-app.yaml
```

Then:

- Set `image.repository` in `charts/sample-app/values.yaml` to the `ecr_repository_urls` output.
- Add the `github_actions_role_arn` output as the repo secret `AWS_ROLE_ARN`, and set the repo variable `AWS_ROLE_CONFIGURED=true`. Until then, CI runs the tests and skips the build and push to ECR.
- Set the Fluent Bit IRSA role ARN in `gitops/platform/fluent-bit.yaml`.

**Tear down**

```bash
kubectl delete -n argocd application root   # removes apps and their load balancers first
cd terraform/envs/dev && terraform destroy
```

## What I'd add next

- Argo CD Image Updater or Kargo, to automate dev→prod promotion with approvals
- External Secrets Operator backed by AWS Secrets Manager
- Karpenter in place of the managed node group, for faster and cheaper scaling
- SLO dashboards, with burn-rate alerts in place of fixed thresholds
