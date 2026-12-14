
# Creates a proxmox_vm_qemu entity

resource "proxmox_virtual_environment_vm" "monitoring_vm" {
  name      = "monitoring-vm"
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
    dedicated = 4096
  }

  disk {
    datastore_id = "local-lvm"
    interface    = "scsi0"
    size         = 80
  }

  initialization {
    ip_config {
      ipv4 {
        address = "10.20.30.22/24"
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