#!/usr/bin/env bash
# One-time Azure setup. Run in Azure Cloud Shell (Bash) or locally after `az login`.
set -euo pipefail

RESOURCE_GROUP=rg-taskboard
LOCATION=koreacentral
ENVIRONMENT=taskboard-env
CONTAINER_APP=taskboard-app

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

# Service principal used by GitHub Actions
SUB_ID=$(az account show --query id -o tsv)
SP=$(az ad sp create-for-rbac --name "github-taskboard" --role contributor \
     --scopes "/subscriptions/$SUB_ID/resourceGroups/$RESOURCE_GROUP" \
     --query "{clientId:appId, clientSecret:password, tenantId:tenant}" -o json)

echo
echo "App URL: https://$URL"
echo
echo "Add this as the AZURE_CREDENTIALS repository secret:"
echo "$SP" | python3 -c "import json,sys;d=json.load(sys.stdin);d['subscriptionId']='$SUB_ID';print(json.dumps(d,indent=2))"
