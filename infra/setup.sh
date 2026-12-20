#!/usr/bin/env bash
# ONE-TIME Azure setup. Run it in Azure Cloud Shell (https://shell.azure.com, Bash)
# or on your computer after `az login`.
#   bash infra/setup.sh
# It creates:
#   1. a Resource Group           (a folder that holds all your Azure resources)
#   2. an Azure Container Registry (a private place to store Docker images)
#   3. a Container Apps environment + Container App (where the container runs)
#   4. a Service Principal         (a "robot login" GitHub Actions uses)
set -euo pipefail

RESOURCE_GROUP=rg-taskboard
LOCATION=southeastasia                  # pick a region near you
ACR_NAME=taskboard$RANDOM               # must be globally unique, letters+numbers only
ENVIRONMENT=taskboard-env
CONTAINER_APP=taskboard-app

echo ">> Registering Azure providers (first time only, can take a few minutes)"
az provider register --namespace Microsoft.CloudShell --wait
az provider register --namespace Microsoft.App --wait
az provider register --namespace Microsoft.OperationalInsights --wait
az provider register --namespace Microsoft.ContainerRegistry --wait
az extension add --name containerapp --upgrade --only-show-errors

echo ">> Creating resource group"
az group create -n "$RESOURCE_GROUP" -l "$LOCATION" -o none

echo ">> Creating container registry $ACR_NAME"
az acr create -n "$ACR_NAME" -g "$RESOURCE_GROUP" --sku Basic --admin-enabled true -o none

echo ">> Creating Container Apps environment"
az containerapp env create -n "$ENVIRONMENT" -g "$RESOURCE_GROUP" -l "$LOCATION" -o none

echo ">> Creating the Container App"
# It starts with Microsoft's sample image. Your own image is built and
# deployed by GitHub Actions on the next push (student subscriptions
# don't allow building images inside Azure with "az acr build").
az containerapp create \
  -n "$CONTAINER_APP" -g "$RESOURCE_GROUP" --environment "$ENVIRONMENT" \
  --image mcr.microsoft.com/k8se/quickstart:latest \
  --target-port 80 --ingress external \
  --min-replicas 0 --max-replicas 1 \
  --cpu 0.25 --memory 0.5Gi \
  --env-vars APP_ENV=azure-production APP_VERSION=initial -o none

echo ">> Letting the Container App pull images from your registry"
ACR_PASSWORD=$(az acr credential show -n "$ACR_NAME" --query "passwords[0].value" -o tsv)
az containerapp registry set -n "$CONTAINER_APP" -g "$RESOURCE_GROUP" \
  --server "$ACR_NAME.azurecr.io" --username "$ACR_NAME" --password "$ACR_PASSWORD" -o none

URL=$(az containerapp show -n "$CONTAINER_APP" -g "$RESOURCE_GROUP" \
      --query properties.configuration.ingress.fqdn -o tsv)

echo ">> Creating a service principal for GitHub Actions"
SUB_ID=$(az account show --query id -o tsv)
SP=$(az ad sp create-for-rbac --name "github-taskboard" --role contributor \
     --scopes "/subscriptions/$SUB_ID/resourceGroups/$RESOURCE_GROUP" \
     --query "{clientId:appId, clientSecret:password, tenantId:tenant}" -o json)
SP_ID=$(echo "$SP" | python3 -c 'import json,sys;print(json.load(sys.stdin)["clientId"])')
ACR_ID=$(az acr show -n "$ACR_NAME" --query id -o tsv)
az role assignment create --assignee "$SP_ID" --role AcrPush --scope "$ACR_ID" -o none

cat <<DONE

============================================================
 Done! Your Container App URL: https://$URL
 (It shows a Microsoft sample page until GitHub Actions deploys your app.)
============================================================
Now in GitHub: repo > Settings > Secrets and variables > Actions

1) Variables tab  > New repository variable
     Name:  ACR_NAME
     Value: $ACR_NAME

2) Secrets tab    > New repository secret
     Name:  AZURE_CREDENTIALS
     Value: (copy everything between the lines)
------------------------------------------------------------
$(echo "$SP" | python3 -c "import json,sys;d=json.load(sys.stdin);d['subscriptionId']='$SUB_ID';print(json.dumps(d,indent=2))")
------------------------------------------------------------
DONE
