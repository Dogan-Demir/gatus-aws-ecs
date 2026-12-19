# Gatus on AWS ECS

A production-style deployment of [Gatus](https://github.com/TwiN/gatus), an open-source uptime monitor, on AWS ECS Fargate. Infrastructure is provisioned with Terraform and deployments run through GitHub Actions, taking the Go source code to a live HTTPS endpoint.

The goal was to move away from configuring AWS by hand and build a repeatable workflow where both infrastructure and application changes go through Git.

**Live:** https://gatus.dogandevops.uk *(torn down when not in use to save cost)*

**Highlights**
- ECS tasks in private subnets, with a NAT gateway per availability zone
- Terraform split into a long-lived bootstrap stack and a destroyable app stack
- GitHub Actions authenticates to AWS with OIDC, so no stored access keys
- Images tagged by git commit SHA for traceable deploys

## Architecture

![Architecture diagram](images/architecture.png)

- **Inbound:** A user resolves `gatus.dogandevops.uk` via Route 53. It's an alias record pointing at the ALB, which sits in the public subnets.
- **TLS:** The ALB terminates HTTPS using the ACM certificate, and all HTTP requests on port 80 are redirected to 443.
- **To the app:** The ALB forwards traffic to the ECS Fargate tasks on port 8080. The tasks run in private subnets, one per AZ, with no public IPs. The tasks' security group only accepts traffic from the ALB's security group.
- **Outbound:** The tasks reach the internet (to pull images from ECR, send logs to CloudWatch and reach the sites Gatus monitors) through the NAT gateway in their own AZ, and from there through the Internet Gateway.
- **Two stacks:** ECR and ACM live in a long-lived bootstrap stack, because they shouldn't be torn down each time. Everything in the VPC (subnets, NATs, ALB, ECS and the DNS record) is in the app stack, which can be destroyed freely.

## Tech stack

- **IaC:** Terraform (reusable modules, S3 remote state, separate bootstrap and app stacks)
- **AWS:** VPC, ECS Fargate, Application Load Balancer, ECR, ACM, Route 53, CloudWatch Logs, IAM
- **CI/CD:** GitHub Actions with OIDC
- **Application:** Go ([Gatus](https://github.com/TwiN/gatus))
- **Container:** multi-stage Docker build, `scratch` final image

## Repository layout

```text
.
├── app/                  Gatus source code (Go)
├── Dockerfile            Multi-stage build
├── task-definition.json  ECS task definition template used by the pipeline
├── infra/
│   ├── bootstrap/        Long-lived: ECR repository, ACM certificate
│   ├── app/              Destroyable: VPC, NAT gateways, ALB, ECS, DNS record
│   └── modules/          vpc, security_groups, alb, ecs, acm, ecr
├── images/               Architecture diagram and screenshots
└── .github/workflows/
    ├── terraform.yaml          Applies infra/app on push to main
    ├── application.yaml        Tests, builds, pushes and deploys the app
    └── terraform-destroy.yaml  Manually destroys infra/app
```

## Design decisions & trade-offs

### Private subnets with a NAT gateway per AZ

The ECS tasks have no public IP, so they can't be reached directly from the internet. The only way in is through the load balancer, which is the only resource that accepts inboud traffic from the internet..

The tasks still need outbound access to pull images from ECR, send logs to CloudWatch and reach the sites Gatus monitors, so each private subnet routes outbound traffic through a NAT gateway. A NAT gateway only lives in one availability zone, so there is one per AZ. If there were a single NAT in eu-west-2a and that AZ failed, the tasks in eu-west-2b would still be running but would lose all outbound access.

The trade-off is cost: two NAT gateways cost roughly double. On a tighter budget I'd use a single NAT gateway and accept that risk, or replace NAT with VPC endpoints for ECR, S3 and CloudWatch, although Gatus would still need NAT to reach external sites.

### Separate bootstrap stack

The Terraform is split into two stacks, each with its own state file. The bootstrap stack holds the ECR repository and the ACM certificate; everything else (VPC, NAT gateways, ALB, ECS and the DNS record) lives in the app stack.

Originally everything was in one stack, so every `terraform destroy` also deleted the ECR repository (and every image in it) and the certificate. Each rebuild then meant pushing images again and waiting for a new certificate to validate. These resources are long-lived, cost little or nothing to keep, and the app stack depends on them, so they now live in bootstrap and are applied once.

The app stack reads bootstrap's outputs, the ECR repository URL and the certificate ARN, using a `terraform_remote_state` data source. The destroy pipeline only ever runs against the app stack, so tearing down the environment can no longer touch the images or the certificate.

### OIDC instead of access keys

Storing AWS access keys in GitHub secrets means keeping long-lived credentials that have to be rotated manually, and if they leak, anyone can use them until they're revoked.

Instead, GitHub Actions authenticates using OIDC. AWS IAM trusts GitHub as an identity provider, and each workflow run receives a signed token from GitHub, which it exchanges for temporary credentials by assuming an IAM role. The role's trust policy only accepts tokens from this repository, and the credentials expire after about an hour, so there are no stored secrets to leak.

There are two roles, following least privilege. The Terraform role has the broad permissions needed to create and destroy infrastructure. The application role can only push images to ECR, register task definitions and update the ECS service, with `iam:PassRole` limited to the ECS execution role. This keeps deployment permissions separate from infrastructure permissions. One gap remains: the application workflow currently assumes the Terraform role briefly to read an output, which is listed under [What I'd do next](#what-id-do-next).

### Container image

The Dockerfile uses a multi-stage build. The first stage uses `golang:alpine` to download dependencies and compile Gatus into a single static binary (`CGO_ENABLED=0`). The final stage starts from `scratch`, an empty image, and copies in only three things: the binary, the CA certificates Gatus needs to make HTTPS checks, and its config file. The Go toolchain, source code and build tools never reach the final image, which is around 26 MB, compared with 374 MB for the `golang:alpine` base image alone.

Using `scratch` means there is no shell, package manager or operating system in the image. That keeps it small and removes most of the attack surface: there are far fewer packages to carry vulnerabilities, and nothing for an attacker to work with if the container were compromised. The container also runs as a non-root user (`65532`). The trade-off is debugging: without a shell, you can't exec into the container, so troubleshooting relies on logs.

The build stage is pinned to the machine doing the build (`--platform=$BUILDPLATFORM`), and Go cross-compiles to the target architecture using `TARGETOS` and `TARGETARCH`. On Apple Silicon, this avoids emulating the whole Go build under x86, which had made local builds extremely slow. In the pipeline, GitHub's runners are already x86, so the same Dockerfile builds natively there too.

## CI/CD

There are three GitHub Actions workflows, all authenticating to AWS through OIDC.

| Workflow | Trigger | What it does |
|---|---|---|
| `terraform.yaml` | Push to `main`, or manual | Runs `terraform init` and `apply` against `infra/app` |
| `application.yaml` | After `terraform.yaml` succeeds, or manual | Tests, builds, pushes and deploys the application |
| `terraform-destroy.yaml` | Manual only | Destroys `infra/app` only; the bootstrap stack is never touched |

The application workflow only runs if the Terraform workflow succeeded, so a failed infrastructure change never results in a deployment.

### Deployment flow

```text
git push to main
   ↓
terraform.yaml: apply infra/app
   ↓
application.yaml
   ↓
Go tests
   ↓
Docker build
   ↓
Push image to ECR, tagged with the git commit SHA
   ↓
Render task definition with the new image
   ↓
Register new task definition revision and update the ECS service
   ↓
ECS starts new tasks; the ALB sends traffic once they pass health checks
   ↓
Old tasks are drained and stopped
   ↓
HTTPS health check against /health, with retries
```

Every image is tagged with the commit SHA rather than `latest`, so each running task can be traced back to the exact commit it was built from.

Terraform creates the ECS service with an initial task definition, but the pipeline owns deployments after that. The service uses `ignore_changes` on `task_definition`, so a later `terraform apply` doesn't roll the service back to the original image.

### Waiting for the deployment

The first version of the pipeline ran the health check immediately after updating the ECS service, and often got a `503`, because the new task was still starting and hadn't yet passed the ALB health checks. A successful ECS API call only means the deployment has started, not that the application is serving traffic. The health check now retries every 10 seconds for up to 12 attempts (about two minutes), so a deployment is only marked as successful once the new version is actually live.

## Troubleshooting

A lot of the learning in this project came from things breaking. Some of the issues I worked through:

- **Terraform failed in GitHub Actions with no AWS credentials.** The runner had no identity in AWS. Fixed by setting up OIDC and having the workflow assume an IAM role.

- **Registering the task definition failed with an access denied error.** The pipeline role was missing `iam:PassRole` for the ECS execution role. Added it, scoped to that one role rather than allowing any role to be passed.

- **ECS tasks failed with `CannotPullContainerError: not found`.** After moving ECR into the bootstrap stack, the repository was new and empty, but ECS was already trying to start tasks. Pushing the image and forcing a new deployment fixed it.

- **The post-deployment health check returned `503`.** It ran before the new task had passed the ALB health checks. Fixed by retrying the check until the application responds (see [CI/CD](#cicd)).

- **The public hostname returned `NXDOMAIN` straight after deploying.** The new DNS record hadn't propagated yet; it resolved after a short wait.

- **Every `terraform destroy` deleted the ECR images and the certificate.** Everything lived in one stack. Fixed by splitting long-lived resources into a separate bootstrap stack with its own state.

- **Local Docker builds on Apple Silicon took many minutes.** Building for `linux/amd64` meant the whole Go build ran under emulation. Fixed by running the build stage natively and cross-compiling with `TARGETOS`/`TARGETARCH`.

- **A push to GitHub was rejected for a 734 MB file.** Terraform's local `.terraform/` provider cache had been committed after the folder restructure. Fixed the `.gitignore` to cover every folder depth and rewrote the unpushed commits without it.

## Screenshots

## What I'd do next

These are deliberate gaps. The focus was on getting a secure, end-to-end deployment working first.

**Security and quality**
- Scan the container image and Terraform code with Trivy (and Checkov), with results in the GitHub Security tab
- Run `terraform fmt`, `validate` and `plan` on pull requests, with `apply` gated behind manual approval
- Have the application pipeline read the execution role ARN with a read-only role, so it never assumes the broader Terraform role
- Enforce a modern TLS policy on the HTTPS listener

**Deployment safety**
- Enable the ECS deployment circuit breaker, so a failing deployment rolls back automatically
- Use `wait-for-service-stability` on the deploy step, so the pipeline waits for ECS itself as well as the URL
- Stop the ECR lifecycle policy from eventually expiring the initial `gatus-v2` image that Terraform deploys on a fresh environment

**Operations**
- CloudWatch alarms on unhealthy targets and ALB 5xx errors
- ECS service auto scaling
- Separate development and production environments

**Cost**
- Run tasks on ARM64 (Graviton), which is cheaper and builds natively on Apple Silicon
- Add VPC endpoints for ECR, S3 and CloudWatch to cut NAT data charges

## Running it yourself

### Locally

```bash
git clone https://github.com/Dogan-Demir/gatus-aws-ecs.git
cd gatus-aws-ecs
docker build -t gatus .
docker run --rm -p 8080:8080 gatus
```

Then open http://localhost:8080. No AWS account is needed.

### On AWS

Prerequisites: an AWS account, a Route 53 hosted zone for your domain, an S3 bucket for Terraform state, and a GitHub OIDC provider with IAM roles for the pipelines.

1. Apply the bootstrap stack once (ECR and the certificate):
   ```bash
   cd infra/bootstrap
   terraform init && terraform apply
   ```
2. Push an initial image to ECR (the ECS service needs one to start).
3. Apply the app stack, or push to `main` and let the pipeline do it:
   ```bash
   cd infra/app
   terraform init && terraform apply
   ```
4. Tear down when finished, either with the `terraform-destroy` workflow or locally:
   ```bash
   cd infra/app
   terraform destroy
   ```
   The bootstrap stack is left in place, so images and the certificate survive.