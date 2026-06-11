# Decoupled Serverless Next.js Deployment on Google Cloud Platform (GCP)

This repository contains a production-ready, highly optimized decoupling pattern for Next.js applications migrated to a fully serverless environment on GCP (mimicking the OpenNext AWS design pattern).

## 🚀 Architectural Overview

To eliminate the monolithic performance bottlenecks of standard framework runtime scaling, the infrastructure splits the application lifecycle into 3 distinct layers:

1. **Edge Router & Cache Layer:** GCP Global HTTP(S) Load Balancer and Cloud CDN manage routing paths.
2. **Static Layer:** Private Google Cloud Storage (GCS) stores `.next/static/*` and `/public/*` assets, serving them via Cloud CDN with a 1-year cache rule.
3. **Compute Microservices (Stateless):**
   - **Main SSR Server:** Cloud Run instance running Next.js in optimized `standalone` output mode.
   - **Dedicated Image Optimizer:** Independent Cloud Run instance running `sharp` processor to offload heavy CPU operations entirely away from core app logic.

## 📁 Repository Structure
- `/image-optimizer`: Isolated NodeJS Express microservice optimized for on-the-fly Image optimization.
- `/terraform`: Complete Infrastructure as Code setup declarations.
- `/.github/workflows`: Automated multi-stage container compilation and zero-downtime deployment pipelines.
- `Dockerfile`: Multi-stage Docker config targeting minimal production space layers.