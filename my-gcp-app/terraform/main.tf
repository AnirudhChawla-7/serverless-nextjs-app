terraform {
  required_providers {
    google = {
      source  = "hashicorp/google"
      version = "~> 5.0"
    }
  }
}

provider "google" {
  project = var.project_id
  region  = var.region
}

# 1. Private Storage Bucket (Static Assets Offloading)
resource "google_storage_bucket" "static_bucket" {
  name                        = "${var.project_id}-nextjs-static-assets"
  location                    = "US"
  uniform_bucket_level_access = true
  public_access_prevention    = "enforced"
}

# 2. Main SSR Cloud Run Service
resource "google_cloud_run_v2_service" "ssr_service" {
  name     = "nextjs-ssr-server"
  location = var.region
  template {
    containers {
      image = "${var.region}-docker.pkg.dev/${var.project_id}/nextjs-repo/ssr-server:latest"
      ports { container_port = 3000 }
    }
  }
}

# 3. Dedicated Image Optimizer Cloud Run Service
resource "google_cloud_run_v2_service" "image_service" {
  name     = "nextjs-image-optimizer"
  location = var.region
  template {
    containers {
      image = "${var.region}-docker.pkg.dev/${var.project_id}/nextjs-repo/image-optimizer:latest"
      ports { container_port = 8080 }
      env {
        name  = "GCS_BUCKET_NAME"
        value = google_storage_bucket.static_bucket.name
      }
    }
  }
}

# IAM Configurations - Cloud Run Services public allow karna (Load Balancer proxy karega)
resource "google_cloud_run_v2_service_iam_member" "allow_unauth_ssr" {
  name     = google_cloud_run_v2_service.ssr_service.name
  location = google_cloud_run_v2_service.ssr_service.location
  role     = "roles/run.invoker"
  member   = "allUsers"
}

resource "google_cloud_run_v2_service_iam_member" "allow_unauth_img" {
  name     = google_cloud_run_v2_service.image_service.name
  location = google_cloud_run_v2_service.image_service.location
  role     = "roles/run.invoker"
  member   = "allUsers"
}

# Image Optimizer microservice ko GCS read permissions dena
resource "google_storage_bucket_iam_member" "optimizer_gcs_access" {
  bucket = google_storage_bucket.static_bucket.name
  role   = "roles/storage.objectViewer"
  member = "serviceAccount:${google_cloud_run_v2_service.image_service.template[0].service_account}"
}

# 4. Network Serverless NEGs (Network Endpoint Groups)
resource "google_compute_region_network_endpoint_group" "ssr_neg" {
  name                  = "ssr-neg"
  network_endpoint_type = "SERVERLESS"
  region                = var.region
  cloud_run { service = google_cloud_run_v2_service.ssr_service.name }
}

resource "google_compute_region_network_endpoint_group" "img_neg" {
  name                  = "img-neg"
  network_endpoint_type = "SERVERLESS"
  region                = var.region
  cloud_run { service = google_cloud_run_v2_service.image_service.name }
}

# Backend Services + Cloud CDN Activation
resource "google_compute_backend_service" "ssr_backend" {
  name        = "ssr-backend-service"
  protocol    = "HTTPS"
  enable_cdn  = true
  backend { group = google_compute_region_network_endpoint_group.ssr_neg.id }
}

resource "google_compute_backend_service" "img_backend" {
  name        = "image-backend-service"
  protocol    = "HTTPS"
  enable_cdn  = true
  backend { group = google_compute_region_network_endpoint_group.img_neg.id }
  cdn_policy {
    cache_mode   = "CACHE_ALL_STATIC"
    default_ttl  = 86400
  }
}

resource "google_compute_backend_bucket" "static_backend_bucket" {
  name        = "static-backend-bucket"
  bucket_name = google_storage_bucket.static_bucket.name
  enable_cdn  = true
}

# 5. URL MAP (Core Decoupling Logic)
resource "google_compute_url_map" "url_map" {
  name            = "nextjs-serverless-url-map"
  default_service = google_compute_backend_service.ssr_backend.id

  host_rule {
    hosts        = [var.domain]
    path_matcher = "nextjs-paths"
  }

  path_matcher {
    name            = "nextjs-paths"
    default_service = google_compute_backend_service.ssr_backend.id

    path_rule {
      paths   = ["/static/*", "/_next/static/*", "/public/*"]
      service = google_compute_backend_bucket.static_backend_bucket.id
    }

    path_rule {
      paths   = ["/_next/image*"]
      service = google_compute_backend_service.img_backend.id
    }
  }
}

# 6. Global Frontend Target Proxy & Forwarding Rule
resource "google_compute_target_http_proxy" "http_proxy" {
  name    = "http-proxy"
  url_map = google_compute_url_map.url_map.id
}

resource "google_compute_global_forwarding_rule" "forwarding_rule" {
  name       = "frontend-forwarding-rule"
  target     = google_compute_target_http_proxy.http_proxy.id
  port_range = "80"
}