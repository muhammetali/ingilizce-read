# The three images of the live server: docker buildx bake -f infra/docker/live.hcl
variable "IMAGES" {
  default = "litline-live"
}
variable "APP_VERSION" {
  default = "unknown"
}

group "default" {
  targets = ["web", "worker", "caddy"]
}

target "web" {
  context    = "backend"
  dockerfile = "../infra/docker/web.Dockerfile"
  target     = "live"
  tags       = ["${IMAGES}/web:${APP_VERSION}"]
}

target "worker" {
  context    = "backend"
  dockerfile = "../infra/docker/worker.Dockerfile"
  target     = "worker"
  contexts   = { web = "target:web" }
  tags       = ["${IMAGES}/worker:${APP_VERSION}"]
}

target "caddy" {
  context    = "infra/caddy"
  dockerfile = "../docker/caddy.Dockerfile"
  contexts   = { web = "target:web", site = "site" }
  tags       = ["${IMAGES}/caddy:${APP_VERSION}"]
}
