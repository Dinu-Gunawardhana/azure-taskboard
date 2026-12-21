#!/usr/bin/env bash
# Removes all Azure resources created by setup.sh
az group delete -n rg-taskboard --yes --no-wait
az ad sp delete --id "$(az ad sp list --display-name github-taskboard --query '[0].appId' -o tsv)"
