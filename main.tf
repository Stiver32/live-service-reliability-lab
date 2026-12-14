terraform {
  required_providers {
    proxmox = {
      source = "bpg/proxmox"
      #latest version as of ...
      version = "0.111.1"
    }
  }
}


provider "proxmox" {
  # Reference vars.tf file to plug in the api_url 
  endpoint = var.api_url

  # Reference secrets.tfvars file to plug in our token_id
  api_token = "${var.token_id}=${var.token_secret}"

  # Default to `true` unless you have TLS working within your pve setup 
  insecure = true
}

# Creates a proxmox_vm_qemu entity

resource "proxmox_virtual_environment_vm" "app_vm" {
  name      = "app-vm"
  node_name = var.proxmox_host

  clone {
    vm_id = 9000
  }

  agent {
    enabled = true
  }

  cpu {
    cores = 2
    type  = "host"
  }

  memory {
    dedicated = 2048
  }

  disk {
    datastore_id = "local-lvm"
    interface    = "scsi0"
    size         = 50
  }

  initialization {
    ip_config {
      ipv4 {
        address = "10.20.30.20/24"
        gateway = "10.20.30.1"
      }
    }
    user_account {
      username = "ubuntu"
      keys = [var.ssh_key]
    }
  }

  network_device {
    bridge = var.nic_name
  }
}