packer {
  required_plugins {
    vsphere = {
      version = ">= 1.2.0"
      source  = "github.com/hashicorp/vsphere"
    }
  }
}

# =============================================================================
# 1. VARIABLES DYNAMIQUES (Livrées par Python)
# =============================================================================

variable "template_name" {
  type    = string
  default = "RHEL-9.3-RKE2-TEMPLATE"
}

variable "num_cpus" {
  type    = number
  default = 2
}

variable "ram_mb" {
  type    = number
  default = 4096
}

variable "disk_size_mb" {
  type    = number
  default = 81920
}

# =============================================================================
# 2. VARIABLES STATIQUES (Livrées par vars.pkrvars.hcl)
# =============================================================================

variable "vcenter_server" { type = string }
variable "vcenter_username" { type = string }
variable "vcenter_password" {
  type      = string
  sensitive = true
}

variable "vcenter_cluster" { type = string }
variable "vcenter_host"    { type = string }
variable "vcenter_insecure" {
  type    = bool
  default = true
}

variable "datacenter" {
  type    = string
  default = "Lydec"
}

variable "datastore" {
  type    = string
  default = "VM_SAP_AUTRES_01_43"
}

variable "folder"  { type = string }
variable "network" {
  type    = string
  default = "VLAN_235"
}

variable "rhsm_username" { type = string }
variable "rhsm_password" {
  type      = string
  sensitive = true
}

variable "proxy_url" {
  type    = string
  default = "http://10.97.243.181:808"
}

variable "iso_path" { type = string }
variable "ansible_ssh_password" {
  type      = string
  sensitive = true
}

variable "builder_ip"      { type = string }
variable "builder_gateway" { type = string }
variable "builder_dns"     { type = string }

# =============================================================================
# 3. SOURCE (Configuration de la VM)
# =============================================================================

source "vsphere-iso" "rhel93" {
  vcenter_server      = var.vcenter_server
  username            = var.vcenter_username
  password            = var.vcenter_password
  insecure_connection = var.vcenter_insecure

  datacenter    = var.datacenter
  cluster       = var.vcenter_cluster
  host          = var.vcenter_host
  folder        = var.folder
  datastore     = var.datastore

  vm_name             = var.template_name
  CPUs                = var.num_cpus
  RAM                 = var.ram_mb
  RAM_reserve_all     = true

  guest_os_type        = "rhel8_64Guest"
  convert_to_template  = true
  notes                = "Built by Packer on ${formatdate("YYYY-MM-DD", timestamp())}"
  disk_controller_type = ["pvscsi"]

  storage {
    disk_size             = var.disk_size_mb
    disk_thin_provisioned = true
  }

  network_adapters {
    network      = var.network
    network_card = "vmxnet3"
  }

  iso_paths      = [var.iso_path]
  http_directory = "http"
  boot_wait      = "10s"

  boot_command = [
    "<esc><wait>",
    "linux inst.ks=http://{{ .HTTPIP }}:{{ .HTTPPort }}/ks.cfg ",
    "ip=${var.builder_ip}::${var.builder_gateway}:255.255.255.192:template-rhel9-3:ens192:none ",
    "nameserver=${var.builder_dns}<enter>"
  ]

  ssh_username = "ansible"
  ssh_password = var.ansible_ssh_password
  ssh_timeout  = "30m"
}

# =============================================================================
# 4. BUILD (Provisioning)
# =============================================================================

build {
  sources = ["source.vsphere-iso.rhel93"]

  # Correction du chemin SFTP pour RHEL 9 avant de lancer Ansible
  provisioner "shell" {
    inline = [
      "sudo mkdir -p /usr/lib/",
      "sudo ln -sf /usr/libexec/openssh/sftp-server /usr/lib/sftp-server"
    ]
  }

  # Installation des binaires RKE2 (Phase de Baking)
  provisioner "ansible" {
    playbook_file = "../ansible/site_packer.yml"
    user          = "ansible"
    use_proxy     = true
    
    # --- MODIFICATIONS CRITIQUES POUR RHEL 9 ---
    extra_arguments = [
      "--extra-vars", "is_packer=true",
      "--extra-vars", "rhsm_username=${var.rhsm_username}",
      "--extra-vars", "rhsm_password=${var.rhsm_password}",
      "--extra-vars", "proxy_url=${var.proxy_url}",
      
      # Fix pour le transfert de fichier (Gathering Facts) sur RHEL 9
      "--extra-vars", "ansible_remote_tmp=/tmp",
      "--extra-vars", "ansible_scp_extra_args='-O'", # Force Legacy SCP (O majuscule)
      "--extra-vars", "ansible_ssh_extra_args='-o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null'"
    ]
  }

  # Nettoyage final
  provisioner "shell" {
    script = "./scripts/cleanup.sh"
  }
}
