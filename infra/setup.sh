#!/usr/bin/env bash
# One-time Azure setup. Run in Azure Cloud Shell (Bash) or locally after `az login`.
set -euo pipefail

RESOURCE_GROUP=rg-taskboard
LOCATION=koreacentral
ENVIRONMENT=taskboard-env
CONTAINER_APP=taskboard-app
GITHUB_REPO=Dinu-Gunawardhana/azure-taskboard
# GitHub may send the repo name with owner and repo ids, so both forms are registered
GITHUB_REPO_WITH_IDS=Dinu-Gunawardhana@171779811/azure-taskboard@1503900095

az provider register --namespace Microsoft.App --wait
az provider register --namespace Microsoft.OperationalInsights --wait
az extension add --name containerapp --upgrade --only-show-errors

az group create -n "$RESOURCE_GROUP" -l "$LOCATION" -o none

az containerapp env create -n "$ENVIRONMENT" -g "$RESOURCE_GROUP" -l "$LOCATION" -o none

# Starts with a placeholder image; the pipeline deploys the real one.
az containerapp create \
  -n "$CONTAINER_APP" -g "$RESOURCE_GROUP" --environment "$ENVIRONMENT" \
  --image mcr.microsoft.com/k8se/quickstart:latest \
  --target-port 80 --ingress external \
  --min-replicas 0 --max-replicas 1 \
  --cpu 0.25 --memory 0.5Gi -o none

URL=$(az containerapp show -n "$CONTAINER_APP" -g "$RESOURCE_GROUP" \
      --query properties.configuration.ingress.fqdn -o tsv)

# Identity for GitHub Actions. It signs in with OIDC, so no password is created.
SUB_ID=$(az account show --query id -o tsv)
TENANT_ID=$(az account show --query tenantId -o tsv)
APP_ID=$(az ad app create --display-name github-taskboard --query appId -o tsv)
az ad sp create --id "$APP_ID" -o none
az role assignment create --assignee "$APP_ID" --role Contributor \
  --scope "/subscriptions/$SUB_ID/resourceGroups/$RESOURCE_GROUP" -o none
for SUBJECT in "$GITHUB_REPO" "$GITHUB_REPO_WITH_IDS"; do
  NAME="github-production-$(echo "$SUBJECT" | grep -q @ && echo ids || echo name)"
  az ad app federated-credential create --id "$APP_ID" --parameters "{
    \"name\": \"$NAME\",
    \"issuer\": \"https://token.actions.githubusercontent.com\",
    \"subject\": \"repo:$SUBJECT:environment:production\",
    \"audiences\": [\"api://AzureADTokenExchange\"]
  }" -o none
done

echo
echo "App URL: https://$URL"
echo
echo "Add these as GitHub repository secrets:"
echo "  AZURE_CLIENT_ID       = $APP_ID"
echo "  AZURE_TENANT_ID       = $TENANT_ID"
echo "  AZURE_SUBSCRIPTION_ID = $SUB_ID"
