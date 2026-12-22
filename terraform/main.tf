# =============================================================================
# 1. RÉCUPÉRATION DES INFOS D'INFRASTRUCTURE (DATA SOURCES)
# =============================================================================

data "vsphere_datacenter" "dc" {
  name = var.datacenter
}

data "vsphere_datastore" "datastore" {
  name          = var.datastore
  datacenter_id = data.vsphere_datacenter.dc.id
}

data "vsphere_resource_pool" "pool" {
  name          = var.resource_pool
  datacenter_id = data.vsphere_datacenter.dc.id
}

data "vsphere_network" "network" {
  name          = var.network
  datacenter_id = data.vsphere_datacenter.dc.id
}

data "vsphere_virtual_machine" "template" {
  name          = var.template_name
  datacenter_id = data.vsphere_datacenter.dc.id
}

# =============================================================================
# 2. DÉPLOIEMENT DES 3 WORKERS
# =============================================================================

resource "vsphere_virtual_machine" "workers" {
  count            = 3
  name             = "poc-worker${count.index + 1}"
  resource_pool_id = data.vsphere_resource_pool.pool.id
  datastore_id     = data.vsphere_datastore.datastore.id

  # Utilisation des variables passées par Python
  num_cpus         = var.vm_cpus
  memory           = var.vm_ram

  guest_id         = data.vsphere_virtual_machine.template.guest_id
  scsi_type        = data.vsphere_virtual_machine.template.scsi_type

  network_interface {
    network_id   = data.vsphere_network.network.id
    adapter_type = data.vsphere_virtual_machine.template.network_interface_types[0]
  }

  disk {
    label            = "disk0"
    # On prend la taille du disque définie dans la template Packer
    size             = data.vsphere_virtual_machine.template.disks.0.size
    thin_provisioned = true
  }

  clone {
    template_uuid = data.vsphere_virtual_machine.template.id

    customize {
      timeout = 30
      linux_options {
        host_name = "poc-worker${count.index + 1}"
        domain    = "lydec.wnet"
      }

      network_interface {
        ipv4_address = "10.97.235.${23 + count.index}"
        ipv4_netmask = 26
      }

      ipv4_gateway    = "10.97.235.1"
      dns_server_list = ["10.97.242.3"]
    }
  }

  wait_for_guest_net_timeout = 5
}

# --- OUTPUTS ---
output "worker_ips" {
  value = vsphere_virtual_machine.workers.*.default_ip_address
}
