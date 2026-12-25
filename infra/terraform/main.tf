terraform {
  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = "~> 4.0"
    }
  }
}

provider "azurerm" {
  features {}
}

resource "azurerm_resource_group" "practice" {
  name     = "rg-terraform-practice"
  location = "koreacentral"
}

resource "azurerm_container_app_environment" "practice" {
  name                = "env-terraform-practice"
  location            = azurerm_resource_group.practice.location
  resource_group_name = azurerm_resource_group.practice.name
}

resource "azurerm_container_app" "practice" {
  name                         = "app-terraform-practice"
  resource_group_name          = azurerm_resource_group.practice.name
  container_app_environment_id = azurerm_container_app_environment.practice.id
  revision_mode                = "Single"

  template {
    min_replicas = 0
    max_replicas = 1

    container {
      name   = "web"
      image  = "mcr.microsoft.com/k8se/quickstart:latest"
      cpu    = 0.25
      memory = "0.5Gi"
    }
  }

  ingress {
    external_enabled = true
    target_port      = 80

    traffic_weight {
      latest_revision = true
      percentage      = 100
    }
  }
}

output "app_url" {
  value = "https://${azurerm_container_app.practice.ingress[0].fqdn}"
}
