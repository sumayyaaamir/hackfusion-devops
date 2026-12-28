variable "region" {
  type    = string
  default = "ap-south-1"
}

variable "registry" {
  description = "Where the three images are published, for example ghcr.io/sumayyaaamir/hackfusion-devops."
  type        = string
}

variable "image_tag" {
  type    = string
  default = "main"
}

variable "ssh_public_key" {
  type = string
}

variable "admin_cidr" {
  description = "Only this address range may use SSH."
  type        = string
}
