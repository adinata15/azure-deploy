#!/usr/bin/env bash
# Create GitHub environments, branch deployment rules, prod approval, and secrets
# from bootstrap Terraform outputs.
#
# Prerequisites:
#   - gh authenticated (gh auth login)
#   - bootstrap applied (cd bootstrap && terraform output)
#   - repository already exists and is the current gh remote, or pass OWNER/REPO
#
# Usage:
#   ./scripts/setup-github-environments.sh
#   ./scripts/setup-github-environments.sh OWNER/REPO

set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
BOOTSTRAP_DIR="${ROOT}/bootstrap"

if ! command -v gh >/dev/null 2>&1; then
  echo "gh is required. Install GitHub CLI, then run: gh auth login" >&2
  exit 1
fi

if ! command -v jq >/dev/null 2>&1; then
  echo "jq is required to parse bootstrap terraform output." >&2
  exit 1
fi

if ! command -v terraform >/dev/null 2>&1; then
  echo "terraform is required to read bootstrap outputs." >&2
  exit 1
fi

REPO="${1:-}"
if [[ -z "${REPO}" ]]; then
  REPO="$(gh repo view --json nameWithOwner -q .nameWithOwner)"
fi

echo "Configuring GitHub environments for ${REPO}"

pushd "${BOOTSTRAP_DIR}" >/dev/null
TENANT_ID="$(terraform output -raw AZURE_TENANT_ID)"
SUBSCRIPTION_ID="$(terraform output -raw AZURE_SUBSCRIPTION_ID)"
PLAN_CLIENT_ID="$(terraform output -raw AZURE_PLAN_CLIENT_ID)"
STATE_ACCOUNT="$(terraform output -raw TF_STATE_STORAGE_ACCOUNT)"
CLIENT_IDS_JSON="$(terraform output -json AZURE_CLIENT_IDS)"
popd >/dev/null

DEV_CLIENT_ID="$(jq -r .dev <<<"${CLIENT_IDS_JSON}")"
UAT_CLIENT_ID="$(jq -r .uat <<<"${CLIENT_IDS_JSON}")"
PROD_CLIENT_ID="$(jq -r .prod <<<"${CLIENT_IDS_JSON}")"

gh secret set AZURE_TENANT_ID --repo "${REPO}" --body "${TENANT_ID}"
gh secret set AZURE_SUBSCRIPTION_ID --repo "${REPO}" --body "${SUBSCRIPTION_ID}"
gh secret set AZURE_PLAN_CLIENT_ID --repo "${REPO}" --body "${PLAN_CLIENT_ID}"
gh variable set TF_STATE_STORAGE_ACCOUNT --repo "${REPO}" --body "${STATE_ACCOUNT}"

VIEWER_LOGIN="$(gh api user -q .login)"
VIEWER_ID="$(gh api user -q .id)"

create_environment() {
  local name="$1"
  local branch="$2"
  local client_id="$3"
  local require_reviewers="${4:-false}"

  echo "Creating environment ${name} (branch ${branch})"

  local payload
  if [[ "${require_reviewers}" == "true" ]]; then
    payload="$(jq -n \
      --argjson reviewer_id "${VIEWER_ID}" \
      '{
        deployment_branch_policy: {
          protected_branches: false,
          custom_branch_policies: true
        },
        prevent_self_review: false,
        reviewers: [
          { type: "User", id: $reviewer_id }
        ]
      }')"
  else
    payload="$(jq -n '{
      deployment_branch_policy: {
        protected_branches: false,
        custom_branch_policies: true
      }
    }')"
  fi

  gh api \
    --method PUT \
    -H "Accept: application/vnd.github+json" \
    "/repos/${REPO}/environments/${name}" \
    --input - <<<"${payload}" >/dev/null

  existing_policy_ids="$(gh api \
    -H "Accept: application/vnd.github+json" \
    "/repos/${REPO}/environments/${name}/deployment-branch-policies" \
    -q '.branch_policies[].id' 2>/dev/null || true)"
  for policy_id in ${existing_policy_ids}; do
    gh api \
      --method DELETE \
      -H "Accept: application/vnd.github+json" \
      "/repos/${REPO}/environments/${name}/deployment-branch-policies/${policy_id}" >/dev/null || true
  done

  gh api \
    --method POST \
    -H "Accept: application/vnd.github+json" \
    "/repos/${REPO}/environments/${name}/deployment-branch-policies" \
    -f name="${branch}" \
    -f type=branch >/dev/null

  gh secret set AZURE_CLIENT_ID --repo "${REPO}" --env "${name}" --body "${client_id}"
}

create_environment "dev" "dev" "${DEV_CLIENT_ID}" "false"
create_environment "uat" "staging" "${UAT_CLIENT_ID}" "false"
create_environment "prod" "master" "${PROD_CLIENT_ID}" "true"

echo
echo "Done."
echo "  Repository secrets: AZURE_TENANT_ID, AZURE_SUBSCRIPTION_ID, AZURE_PLAN_CLIENT_ID"
echo "  Repository variable: TF_STATE_STORAGE_ACCOUNT"
echo "  Environments: dev (dev), uat (staging), prod (master + reviewer ${VIEWER_LOGIN})"
echo
echo "Create long-lived branches if they are missing:"
echo "  git branch dev master && git push -u origin dev"
echo "  git branch staging master && git push -u origin staging"
