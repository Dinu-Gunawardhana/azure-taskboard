#!/usr/bin/env bash
# Deletes EVERYTHING created by setup.sh so you stop using Azure credit.
az group delete -n rg-taskboard --yes --no-wait
az ad sp delete --id "$(az ad sp list --display-name github-taskboard --query '[0].appId' -o tsv)"
echo "Deletion started. It finishes in a few minutes."
