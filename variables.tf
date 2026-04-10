variable "tag" {
  type        = string
  description = "Tag used to name and identify resources"
}

variable "location" {
  type        = string
  description = "Azure region where resources will be deployed"
}

variable "vm_size" {
  type        = string
  description = "Azure VM size/SKU for all virtual machines"
}

variable "ssh_public_key" {
  type        = string
  description = "Path to the SSH public key file used for VM admin access"
}
