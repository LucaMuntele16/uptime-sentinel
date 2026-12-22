# Uptime Sentinel

Uptime Sentinel is a lightweight serverless website monitoring tool built with Python, Docker, and AWS (Lambda & DynamoDB). Infrastructure is defined in Terraform and deployed automatically from GitHub Actions, with no long-lived AWS keys.

It checks a configurable list of URLs, measures response latency, classifies each site's health (UP, DEGRADED, or DOWN), and stores check history in DynamoDB with automatic TTL expiration.

## Architecture

```mermaid
flowchart LR
  EB[EventBridge schedule] --> L[Lambda checker<br/>container image]
  L -->|HTTP GET| S[Monitored websites]
  L -->|results + TTL| D[(DynamoDB)]
  ECR[(ECR)] -.->|image| L
  L -.->|metrics| CW[CloudWatch alarms]
  CW --> SNS[SNS topic] --> M[Email]
```

## CI/CD

```mermaid
flowchart LR
  PR[Pull request] --> CI[pytest]
  PR --> PL[terraform plan<br/>posted as comment]
  CI --> M[Merge to main]
  PL --> M
  M --> T[Tests]
  T --> B[Build image,<br/>tag = commit sha, push to ECR]
  B --> A[terraform apply]
  A --> L[Lambda runs new image]
```

**On every pull request**
- unit tests run (`pytest`)
- `terraform fmt`, `validate` and `plan` run with a read-only AWS role; the plan is posted as a PR comment (AWS account id masked)
- `main` is protected by a ruleset: changes only through a PR, and the required checks must pass before merging

**On every merge to `main`**
- tests run again, then the image is built, tagged with the short commit sha and pushed to ECR (the build is skipped if that tag already exists, so a re-run is safe)
- `terraform plan` is saved to a file and `terraform apply` executes exactly that plan
- the workflow waits for the Lambda update to finish and prints the deployed image tag

## What this project demonstrates

- **Keyless AWS access from CI**: GitHub Actions authenticates with OIDC and gets short-lived credentials. No access keys are stored in GitHub or in the repo.
- **Least privilege, split by trust**: two IAM roles, one read-only for pull requests (`plan`), one for deployments that can only be assumed from `main`. The deploy role can manage IAM roles only under the project's own name prefix, and the pipeline roles live in a separate Terraform stack, so the pipeline cannot change its own permissions.
- **Infrastructure as code**: Terraform modules, remote state in S3 with encryption and state locking.
- **Reproducible deploys**: the image tag equals the commit, so the code running in AWS can always be traced back to a commit.
- **Containerized Lambda**: the same image runs locally and in AWS.
- **Monitoring and alerting**: CloudWatch alarms on Lambda errors and on missing invocations (this catches a stopped schedule, which produces no errors at all), with notifications through SNS email. The alert address is injected from a GitHub secret and never stored in the repo.

## Features

- **Configurable endpoints** (`app/config/sites.yaml`): manage monitored sites in YAML without changing application code.
- **Health classification** (`app/checker/classify.py`): DOWN (timeouts, DNS or connection errors), DEGRADED (HTTP >= 500 or slow responses above `threshold_ms`), or UP.
- **HTTP probe** (`app/checker/checker.py`): measures latency with `time.perf_counter()` and catches network exceptions safely.
- **DynamoDB persistence** (`app/checker/storage.py`): composite key (site + ISO 8601 timestamp), floats converted via `Decimal(str(...))`, Unix epoch `ttl`.
- **Lambda entrypoint and container** (`app/checker/handler.py`, `Dockerfile`, `docker-compose.yml`): built on the official AWS Lambda Python 3.12 base image, used for local simulation and cloud deployment.
- **Automated tests** (`tests/`): unit tests with mocks, and integration tests against DynamoDB Local via pytest.

## Security

- No AWS access keys anywhere: CI uses OIDC, the Lambda uses its execution role.
- No secrets in the repository; account-specific values live in GitHub repository variables and local, git-ignored Terraform variable files.
- Account ids are masked in workflow logs and in plan comments.
- Terraform state is stored in an encrypted S3 bucket with locking.
- `main` can only be changed through a pull request with passing checks.

## Local development

### Ports and container networking

Each Docker container runs in its own isolated network with its own `localhost`. This is how ports map between your host machine (Windows) and the containers during local testing:

- **DynamoDB Local** (`-p 8000:8000`): host port 8000 maps to container port 8000. Scripts running on your machine (pytest, `create_table.py`, aws cli) connect to `http://localhost:8000`.
- **Lambda checker** (`-p 9000:8080`): host port 9000 maps to the Lambda Runtime Interface Emulator's internal port 8080. You trigger the function from your terminal via `http://localhost:9000`.

Container-to-container communication:

- With Docker Compose, both containers share an internal network, so the checker connects directly to `http://dynamodb-local:8000`.
- With standalone containers, `checker:local` reaches DynamoDB through the host machine via `http://host.docker.internal:8000`.

### Setup

```bash
python -m venv .venv
source .venv/Scripts/activate
python -m pip install -r app/checker/requirements.txt
```

### Option A: end-to-end with Docker Compose

```bash
# build and start DynamoDB Local + Lambda container
docker compose up -d --build
docker compose ps

# create the local DynamoDB table
export AWS_ACCESS_KEY_ID=local
export AWS_SECRET_ACCESS_KEY=local
export AWS_DEFAULT_REGION=eu-central-1
DYNAMODB_ENDPOINT=http://localhost:8000 python tests/integration/create_table.py

# invoke the Lambda function locally
curl -XPOST "http://localhost:9000/2015-03-31/functions/function/invocations" -d '{}'

# verify saved items in DynamoDB
aws dynamodb scan --table-name uptime-results --endpoint-url http://localhost:8000

# stop and clean up
docker compose down
```

### Option B: standalone containers and pytest

```bash
# start DynamoDB Local and run unit + integration tests
docker run -d -p 8000:8000 --name dynamodb-local amazon/dynamodb-local
DYNAMODB_ENDPOINT=http://localhost:8000 AWS_ACCESS_KEY_ID=local AWS_SECRET_ACCESS_KEY=local AWS_DEFAULT_REGION=eu-central-1 python tests/integration/create_table.py
DYNAMODB_ENDPOINT=http://localhost:8000 AWS_ACCESS_KEY_ID=local AWS_SECRET_ACCESS_KEY=local AWS_DEFAULT_REGION=eu-central-1 python -m pytest -v

# build and run the Lambda container manually
docker build -f app/checker/Dockerfile -t checker:local .
docker run --rm -p 9000:8080 \
  -e DYNAMODB_ENDPOINT=http://host.docker.internal:8000 \
  -e AWS_ACCESS_KEY_ID=local \
  -e AWS_SECRET_ACCESS_KEY=local \
  -e AWS_DEFAULT_REGION=eu-central-1 \
  checker:local
```