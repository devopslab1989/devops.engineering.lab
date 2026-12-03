resource "google_artifact_registry_repository" "app_repo" {
  location      = var.region
  repository_id = var.repo_id
  description   = "Container images for devops.engineering.lab"
  format        = "DOCKER"
  project       = var.project_id
}

output "artifact_registry_url" {
  value       = "${var.region}-docker.pkg.dev/${var.project_id}/${google_artifact_registry_repository.app_repo.repository_id}"
  description = "Base Docker registry URL"
}

resource "google_cloud_run_v2_service" "web" {
  name                = "devops-lab-web"
  location            = var.region
  ingress             = "INGRESS_TRAFFIC_ALL"
  deletion_protection = false

  template {
    containers {
      image = "${var.region}-docker.pkg.dev/${var.project_id}/${google_artifact_registry_repository.app_repo.repository_id}/web:latest"

      ports {
        container_port = 80
      }
    }
  }
}

resource "google_cloud_run_v2_service_iam_member" "public_invoker" {
  name     = google_cloud_run_v2_service.web.name
  location = google_cloud_run_v2_service.web.location
  role     = "roles/run.invoker"
  member   = "allUsers"
}

# Serverless Network Endpoint Group pointing to Cloud Run
resource "google_compute_region_network_endpoint_group" "cloudrun_neg" {
  name                  = "cloudrun-neg"
  network_endpoint_type = "SERVERLESS"
  region                = var.region

  cloud_run {
    service = google_cloud_run_v2_service.web.name
  }
}

# Reserve a static global IP address
resource "google_compute_global_address" "lb_ip" {
  name = "web-lb-static-ip"
}

# Managed SSL Certificate for arindamsengupta.com
resource "google_compute_managed_ssl_certificate" "web_cert" {
  name = "arindamsengupta-ssl-cert"

  managed {
    domains = [var.domain_name]
  }
}

# Backend service
resource "google_compute_backend_service" "default" {
  name                  = "web-backend-service"
  load_balancing_scheme = "EXTERNAL_MANAGED"

  backend {
    group = google_compute_region_network_endpoint_group.cloudrun_neg.id
  }
}

# URL map routing all requests to backend service .
resource "google_compute_url_map" "default" {
  name            = "web-url-map"
  default_service = google_compute_backend_service.default.id
}

# Target HTTPS Proxy using managed certificate
resource "google_compute_target_https_proxy" "default" {
  name             = "web-https-proxy"
  url_map          = google_compute_url_map.default.id
  ssl_certificates = [google_compute_managed_ssl_certificate.web_cert.id]
}

# Global Forwarding Rule on Port 443
resource "google_compute_global_forwarding_rule" "https" {
  name                  = "web-https-forwarding-rule"
  target                = google_compute_target_https_proxy.default.id
  port_range            = "443"
  ip_address            = google_compute_global_address.lb_ip.address
  load_balancing_scheme = "EXTERNAL_MANAGED"
}
