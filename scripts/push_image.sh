#!/usr/bin/env bash
# stop on any error, unset variable or failed pipe
set -euo pipefail

# refuse to build if there are uncommitted changes
if [ -n "$(git status --porcelain)" ]; then # (the image tag would not match the code)
  echo "ERROR: uncommitted changes, commit first" >&2
  exit 1
fi

# # read the ecr repository url from terraform state
REPO_URL=$(cd terraform/envs/dev && terraform output -raw repository_url)

# use the short commit sha as the image tag
TAG=$(git rev-parse --short HEAD)

# log in to the registry (server only, not the repo)
REGISTRY=${REPO_URL%%/*}
aws ecr get-login-password --region eu-central-1 | docker login --username AWS --password-stdin "$REGISTRY"

# build for lambda: x86_64, without provenance metadata
docker build --platform linux/amd64 --provenance=false -f app/checker/Dockerfile -t "$REPO_URL:$TAG" .

#  push the image; ecr rejects an existing tag (immutable)
docker push "$REPO_URL:$TAG"

echo "pushed $REPO_URL:$TAG"