#!/usr/bin/env bash
set -euo pipefail

# 1. stop if there are uncommitted changes
if [ -n "$(git status --porcelain)" ]; then
  echo "ERROR: uncommitted changes, commit first" >&2
  exit 1
fi

# 2. get the repository url from terraform
REPO_URL=$(cd terraform/envs/dev && terraform output -raw repository_url)

# 3. tag = short commit sha
TAG=$(git rev-parse --short HEAD)

# 4. login to ecr
REGISTRY=${REPO_URL%%/*}
aws ecr get-login-password --region eu-central-1 | docker login --username AWS --password-stdin "$REGISTRY"

# 5. build
docker build --platform linux/amd64 --provenance=false -f app/checker/Dockerfile -t "$REPO_URL:$TAG" .

# 6. push
docker push "$REPO_URL:$TAG"

echo "pushed $REPO_URL:$TAG"