variable "project_id" {
  type        = string
  description = "Aapka GCP Project ID"
}

variable "region" {
  type        = string
  default     = "us-central1"
  description = "GCP Region jahan resources deploy honge"
}

variable "domain" {
  type        = string
  default     = "example.com"
  description = "Aapka custom domain (agar hai toh, nahi toh fake chalega assignment ke liye)"
}