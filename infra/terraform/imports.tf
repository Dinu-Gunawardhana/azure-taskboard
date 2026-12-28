# setup.sh already created these resources. The import blocks make Terraform
# take over the existing ones instead of creating a second copy.

locals {
  resource_group_id = "/subscriptions/${var.subscription_id}/resourceGroups/rg-taskboard"
}

import {
  to = azurerm_resource_group.taskboard
  id = local.resource_group_id
}

import {
  to = azurerm_container_app_environment.taskboard
  id = "${local.resource_group_id}/providers/Microsoft.App/managedEnvironments/taskboard-env"
}

import {
  to = azurerm_container_app.taskboard
  id = "${local.resource_group_id}/providers/Microsoft.App/containerApps/taskboard-app"
}
