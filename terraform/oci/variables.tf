variable "compartment_ocid" {
  description = "Compartment that holds the project (the tenancy OCID works for a trial account)."
  type        = string
}

variable "region" {
  type    = string
  default = "ap-mumbai-1"
}

variable "ssh_public_key" {
  description = "Public key allowed to log in to the servers. Ansible uses the matching private key."
  type        = string
}

variable "admin_cidr" {
  description = "Only this address range may use SSH, for example 203.0.113.7/32."
  type        = string
}

variable "shape" {
  description = "VM.Standard.E2.1.Micro is Always Free (two per tenancy)."
  type        = string
  default     = "VM.Standard.E2.1.Micro"
}
