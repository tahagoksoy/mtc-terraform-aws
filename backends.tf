terraform {
  cloud {

    organization = "IDEALNETWORKS"

    workspaces {
      name = "ecs"
    }
  }
}