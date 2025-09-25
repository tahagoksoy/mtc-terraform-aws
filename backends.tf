# terraform {
#   cloud {

#     organization = "IDEALNETWORKS"

#     workspaces {
#       name = "ecs"
#     }
#   }
# }

terraform {
  backend "s3" {
    bucket       = "mtc-app-state-008"
    key          = "terraform.tfstate"
    region       = "us-east-1"
    profile      = "vscode"
    use_lockfile = true
  }
}
