# Creates a proxmox_vm_qemu entity
resource "proxmox_virtual_environment_vm" "ub-docker-server" {
  name      = "ub-docker-server"
  node_name = var.proxmox_host
  clone {
    vm_id = 9000
  }
  agent {
    enabled = true
  }
  cpu {
    cores = 4
    type  = "host"
  }
  memory {
    dedicated = 12000
  }
  disk {
    datastore_id = "local-lvm"
    interface    = "scsi0"
    size         = 100
  }
  initialization {
    ip_config {
      ipv4 {
        address = "10.20.30.10/24"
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