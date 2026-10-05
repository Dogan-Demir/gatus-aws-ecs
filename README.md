# Gatus on AWS ECS

A production-style deployment of [Gatus](https://github.com/TwiN/gatus) on AWS ECS Fargate, provisioned with Terraform and deployed through GitHub Actions.

The project takes a Go application from source code to a publicly accessible HTTPS service. Terraform manages the AWS infrastructure, Docker packages the application, Amazon ECR stores the container images, and GitHub Actions handles testing, image delivery and ECS deployments.

The main goal was to build and understand the complete path from application code to a running cloud service, rather than manually configuring AWS resources through the console.

## Architecture

```text
                    ┌──────────────────────┐
                    │      Developer       │
                    │   Git push / PR      │
                    └──────────┬───────────┘
                               │
                               ▼
                    ┌──────────────────────┐
                    │    GitHub Actions    │
                    │                      │
                    │  Go tests             │
                    │  Docker build        │
                    │  AWS OIDC            │
                    │  ECR push             │
                    │  ECS deployment      │
                    └──────────┬───────────┘
                               │
                               ▼
                    ┌──────────────────────┐
                    │      Amazon ECR      │
                    │                      │
                    │   Gatus container    │
                    └──────────┬───────────┘
                               │
                               ▼
                    ┌──────────────────────┐
                    │     ECS Fargate      │
                    │                      │
                    │   Gatus service      │
                    │      :8080           │
                    └──────────┬───────────┘
                               │
                               ▼
                    ┌──────────────────────┐
                    │ Application Load     │
                    │ Balancer             │
                    │                      │
                    │ HTTP → HTTPS         │
                    │ HTTPS → :8080        │
                    └──────────┬───────────┘
                               │
                               ▼
                 https://gatus.dogandevops.uk
```

The AWS infrastructure is built in `eu-west-2` and includes:

* Custom VPC
* Public and private subnets
* Internet Gateway
* NAT Gateway
* Route tables
* Security groups
* ECS Fargate cluster and service
* Application Load Balancer
* HTTP to HTTPS redirect
* AWS Certificate Manager certificate
* Amazon ECR repository
* CloudWatch log group
* IAM roles for ECS
* GitHub Actions OIDC authentication

## Live URL

When the infrastructure is deployed, the Gatus dashboard is available at:

**https://gatus.dogandevops.uk**

The public endpoint is served through the Application Load Balancer over HTTPS.

The ALB terminates TLS using an ACM certificate and forwards traffic to the Gatus container on port `8080`.

## What I Built

### Infrastructure as Code

The AWS environment is defined using modular Terraform rather than being created manually through the AWS console.

Terraform manages:

* VPC and networking
* Subnets and routing
* Security groups
* ECS cluster
* ECS task definition
* ECS service
* Fargate configuration
* Application Load Balancer
* Target group and listeners
* ACM certificate
* ECR repository
* CloudWatch logging
* IAM roles and policies

The infrastructure can therefore be recreated from the repository rather than depending on a manually configured AWS environment.

### Containerised Go Application

Gatus is packaged as a Docker image and stored in Amazon ECR.

The application is built for the ECS runtime architecture and pushed to ECR using a commit-based image tag.

For example:

```text
647932856976.dkr.ecr.eu-west-2.amazonaws.com/gatus:<git-sha>
```

This means deployments can reference a specific image version rather than relying on a mutable `latest` tag.

### ECS Fargate

The application runs as an ECS service using AWS Fargate.

The task definition specifies:

* CPU: `256`
* Memory: `512 MB`
* Container port: `8080`
* Linux
* `X86_64`
* CloudWatch logging
* ECR image
* ECS task execution role

The ECS service is connected to the Application Load Balancer through an ALB target group.

### Load Balancing and HTTPS

The Application Load Balancer provides the public entry point for the application.

The listeners are configured so that:

```text
HTTP :80
    ↓
Redirect
    ↓
HTTPS :443
    ↓
ECS target group
    ↓
Gatus :8080
```

AWS Certificate Manager provides the TLS certificate used by the HTTPS listener.

### Monitoring

Gatus itself acts as the application's health monitoring dashboard.

The ECS container also sends application logs to CloudWatch through the `awslogs` logging driver.

The deployment pipeline performs an external health check against:

```text
https://gatus.dogandevops.uk/health
```

The health check waits for the new ECS deployment to become available before considering the deployment successful.

## Tech Stack

### Cloud

* AWS
* ECS Fargate
* Amazon ECR
* Application Load Balancer
* AWS Certificate Manager
* CloudWatch Logs
* IAM
* VPC
* Route tables
* Internet Gateway
* NAT Gateway

### Infrastructure

* Terraform
* Terraform modules
* HCL

### Application

* Go
* Gatus
* Docker

### CI/CD

* GitHub Actions
* GitHub Actions OIDC
* AWS IAM
* Amazon ECR
* ECS deployment actions

## Infrastructure

The Terraform configuration is split into modules so that individual infrastructure components have their own responsibility.

The current modules include:

```text
modules/
├── alb/
├── acm/
├── ecr/
├── ecs/
├── security_groups/
└── vpc/
```

The root Terraform configuration wires these modules together.

For example, the ECS module receives networking, security group, ECR and ALB values from the other modules rather than hard-coding resource IDs.

This keeps the infrastructure reusable and makes the dependencies between AWS services explicit.

## CI/CD

GitHub Actions is responsible for the application delivery process.

The workflow performs the following stages:

1. Check out the repository.
2. Install Terraform.
3. Authenticate to AWS using GitHub Actions OIDC.
4. Initialise Terraform.
5. Retrieve the ECS execution role from Terraform state.
6. Set up Go.
7. Run Gatus tests.
8. Build the Docker image.
9. Authenticate to Amazon ECR.
10. Tag the image with the Git commit SHA.
11. Push the image to ECR.
12. Render the ECS task definition with the new image.
13. Deploy the task definition to the ECS service.
14. Wait for the application to become available.
15. Run an HTTPS health check.

The workflow deliberately does not use long-lived AWS access keys.

Instead, GitHub Actions assumes an AWS IAM role using OpenID Connect.

This means the workflow receives temporary AWS credentials for the deployment rather than storing an AWS access key and secret in GitHub.

## Deployment Flow

A typical application deployment looks like this:

```text
Git push
   ↓
GitHub Actions
   ↓
Go tests
   ↓
Docker build
   ↓
ECR authentication
   ↓
Push image tagged with commit SHA
   ↓
Render ECS task definition
   ↓
Register new task definition revision
   ↓
Update ECS service
   ↓
Fargate starts new task
   ↓
ALB target becomes healthy
   ↓
HTTPS health check
   ↓
Deployment complete
```

One of the useful parts of the deployment process was handling the fact that an ECS deployment is not instantaneous.

The first version of the health check ran immediately after the ECS deployment and could receive a `503` while the new task was still starting.

The pipeline was changed to retry the health endpoint until the application became ready.

The final deployment therefore waits for the application rather than assuming that a successful ECS API call means the application is already serving traffic.

## Security

The project uses several AWS security mechanisms rather than relying on static credentials.

### GitHub Actions OIDC

GitHub Actions authenticates to AWS through OpenID Connect.

The workflow assumes the deployment role:

```text
gatus-application-pipeline
```

This avoids storing long-lived AWS credentials in GitHub.

### IAM Permissions

The GitHub Actions role is given the permissions required to:

* Register ECS task definitions
* Update the ECS service
* Describe ECS services and task definitions
* Pass the ECS execution role

The `iam:PassRole` permission is scoped to the ECS execution role rather than granting unrestricted role passing.

### ECS Execution Role

The ECS task definition uses a dedicated execution role.

This allows ECS to:

* Pull the private image from ECR
* Send container logs to CloudWatch

The execution role is separate from the GitHub Actions deployment role.

This separation keeps the responsibilities of the CI/CD identity and the ECS runtime identity distinct.

### Network Security

Security groups control communication between the load balancer and ECS service.

The application listens on port `8080`, while public traffic enters through the ALB on ports `80` and `443`.

The ALB handles the public HTTPS connection and forwards traffic to the ECS service.

## Project Structure

```text
.
├── .github/
│   └── workflows/
│       └── application.yaml
│
├── app/
│   ├── Dockerfile
│   ├── config.yaml
│   └── ...
│
├── infra/
│   ├── modules/
│   │   ├── alb/
│   │   ├── acm/
│   │   ├── ecr/
│   │   ├── ecs/
│   │   ├── security_groups/
│   │   └── vpc/
│   │
│   ├── main.tf
│   ├── variables.tf
│   ├── outputs.tf
│   ├── provider.tf
│   └── ...
│
├── .gitignore
├── README.md
└── ...
```

The application and infrastructure are deliberately separated.

`app/` contains the containerised application.

`infra/` contains the AWS infrastructure.

`.github/workflows/` contains the CI/CD automation.

## Running Locally

Clone the repository:

```bash
git clone https://github.com/Dogan-Demir/gatus-aws-ecs.git
cd gatus-aws-ecs
```

Run Gatus locally using Go:

```bash
cd app
go run .
```

Or build and run the Docker image:

```bash
docker build -t gatus .
docker run --rm -p 8080:8080 gatus
```

The application can then be accessed at:

```text
http://localhost:8080
```

The local environment does not require AWS, ECS or GitHub Actions.

## Terraform

Terraform is used to provision the AWS infrastructure.

Initialise Terraform:

```bash
cd infra
terraform init
```

Review the planned infrastructure changes:

```bash
terraform plan
```

Apply the infrastructure:

```bash
terraform apply
```

Terraform creates the required AWS resources and connects the modules together through their outputs.

The ECS module, for example, receives the ECR repository URI and ALB target group ARN from the relevant modules.

This means the ECS configuration does not need manually copied AWS resource IDs.

## Deployment

Application deployments are handled through GitHub Actions.

A deployment:

1. Builds the application.
2. Runs the Go tests.
3. Builds the Docker image.
4. Tags the image using the Git commit SHA.
5. Pushes the image to ECR.
6. Updates the ECS task definition.
7. Deploys the new revision to the ECS service.
8. Waits for the service to become available.
9. Verifies the public HTTPS health endpoint.

The resulting deployment is therefore reproducible from Git rather than requiring manual changes inside the AWS console.

## Destroying Infrastructure

The infrastructure can be removed using Terraform:

```bash
cd infra
terraform destroy
```

This was also used during development to test that the environment could be torn down and recreated successfully.

Testing the destroy and recreate path was important because infrastructure should not depend on resources that were manually created and forgotten outside Terraform.

When using AWS resources such as Fargate, NAT Gateway, ALB and CloudWatch, the environment should be destroyed when it is no longer required to avoid unnecessary costs.

## What I Learned

This project was mainly about understanding how the individual pieces of a cloud deployment fit together.

Some of the key areas I worked through were:

### Terraform

* Building reusable Terraform modules
* Passing values between modules
* Managing dependencies between AWS resources
* Using Terraform outputs
* Understanding Terraform state
* Creating IAM resources through Terraform
* Moving from manually created AWS infrastructure toward Infrastructure as Code

### AWS Networking

* VPC design
* Public and private subnets
* Route tables
* Internet Gateway
* NAT Gateway
* Security groups
* Understanding how traffic reaches an ECS task through an ALB

### ECS

* ECS clusters
* Fargate task definitions
* ECS services
* Task revisions
* Container ports
* ALB target groups
* ECS execution roles
* Container logging
* Understanding the difference between an ECS service, task and task definition

### Docker

* Building container images
* Tagging images
* Pushing images to ECR
* Understanding architecture compatibility
* Running the same container locally and on ECS

### IAM

* ECS execution roles
* GitHub Actions deployment roles
* `iam:PassRole`
* Least-privilege permissions
* Separating deployment permissions from runtime permissions

### GitHub Actions

* Workflow triggers
* GitHub Actions environments
* AWS OIDC authentication
* Temporary AWS credentials
* Passing Terraform outputs into later workflow steps
* Automated Docker builds
* ECS deployments
* Deployment health checks and retries

### Troubleshooting

A significant part of the project was dealing with real deployment failures rather than only following a happy path.

For example:

* Terraform initially failed in GitHub Actions because the runner had no AWS credentials.
* GitHub Actions initially lacked `iam:PassRole` permission when registering the ECS task definition.
* ECS attempted to pull an image tag that did not exist in ECR.
* The deployment health check initially ran before the new ECS task was ready and returned `503`.
* DNS propagation temporarily caused the public hostname to return `NXDOMAIN`.

Working through these failures helped reinforce how the application, container registry, IAM, ECS, load balancer and DNS layers depend on each other.

## Future Improvements

The current platform is intentionally focused on getting a complete deployment pipeline working end-to-end.

Potential improvements include:

* Move ECS tasks fully into private subnets with no public IPs.
* Tighten security group rules further.
* Add ECS service auto scaling.
* Add deployment rollback handling.
* Add separate development and production environments.
* Add Terraform formatting and validation checks to CI.
* Add TFLint and Checkov security scanning.
* Add container vulnerability scanning with Trivy.
* Add Terraform remote state with an S3 backend.
* Add CloudWatch alarms.
* Add richer Gatus health checks.
* Add application alerting through Gatus.
* Add blue/green or rolling deployment strategies.
* Add a more comprehensive release process.

## Why I Built This

I wanted a project that demonstrated more than simply deploying a Docker container to AWS.

The objective was to understand the full deployment lifecycle:

### IMAGE TO ADD

The project gave me practical experience with the infrastructure and deployment problems that appear between writing an application and actually running it reliably in the cloud.

It also gave me a foundation for going further into AWS, Terraform, Docker, CI/CD and platform engineering.
