terraform {
  required_version = ">= 1.6"

  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = "~> 4.0"
    }
  }
}

provider "azurerm" {
  features {}

  subscription_id = var.subscription_id

  # setup.sh already registers the providers this project needs
  resource_provider_registrations = "none"
}

resource "azurerm_resource_group" "taskboard" {
  name     = "rg-taskboard"
  location = "koreacentral"

  lifecycle {
    prevent_destroy = true
  }
}

resource "azurerm_container_app_environment" "taskboard" {
  name                = "taskboard-env"
  location            = azurerm_resource_group.taskboard.location
  resource_group_name = azurerm_resource_group.taskboard.name

  workload_profile {
    name                  = "Consumption"
    workload_profile_type = "Consumption"
  }

  lifecycle {
    # Replacing the environment would change the app's URL
    prevent_destroy = true

    # setup.sh lets Azure create the log workspace, so keep whatever is there
    ignore_changes = [log_analytics_workspace_id, logs_destination]
  }
}

resource "azurerm_container_app" "taskboard" {
  name                         = "taskboard-app"
  resource_group_name          = azurerm_resource_group.taskboard.name
  container_app_environment_id = azurerm_container_app_environment.taskboard.id
  revision_mode                = "Single"
  workload_profile_name        = "Consumption"

  template {
    min_replicas = 0
    max_replicas = 1

    container {
      name   = "taskboard-app"
      image  = var.image
      cpu    = 0.25
      memory = "0.5Gi"

      env {
        name  = "APP_ENV"
        value = "azure-production"
      }
    }

    http_scale_rule {
      name                = "http-scaler"
      concurrent_requests = "10"
    }
  }

  ingress {
    external_enabled = true
    target_port      = 3000
    transport        = "http"

    traffic_weight {
      latest_revision = true
      percentage      = 100
    }
  }

  lifecycle {
    prevent_destroy = true

    ignore_changes = [
      # The GitHub Actions pipeline sets these on every deploy
      template[0].container[0].image,
      template[0].container[0].env,
      # Azure fills this in
      max_inactive_revisions,
      # Secrets are managed in Azure, never in this public repository
      secret,
    ]
  }
}

output "app_url" {
  value = "https://${azurerm_container_app.taskboard.ingress[0].fqdn}"
}
