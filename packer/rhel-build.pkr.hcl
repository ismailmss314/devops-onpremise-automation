#packer {
#  required_plugins {
#    qemu = {
#      source  = "github.com/hashicorp/qemu"
#      version = ">= 1.0.0"
#    }
#    ansible = {
#      source  = "github.com/hashicorp/ansible"
#      version = ">= 1.1.4"
#    }
#  }
#}
#
#source "qemu" "rhel-rke2" {
#  iso_url      = "packer/iso/rhel-9.3-x86_64-dvd.iso"
#  iso_checksum = "none"
#  output_directory = "output-rhel-final"
#  qemu_binary = "/usr/libexec/qemu-kvm"
#  accelerator = "kvm"
#  headless = true
#  cpus   = 2
#  memory = 4096
#  disk_size = "20G"
#  format    = "qcow2"
#  http_directory = "packer/http"
#  boot_wait = "15s"
#
#  vnc_bind_address = "127.0.0.1"
#  vnc_port_min     = 5902
#  vnc_port_max     = 5902
#
#  qemuargs = [
#    ["-machine", "q35,accel=kvm"],
#    ["-cpu", "host"],
#    ["-device", "virtio-net,netdev=user.0"]
#  ]
#
#  boot_command = [
#    "<wait5>",
#    "<tab><wait>",
#    " inst.text inst.ks=http://{{ .HTTPIP }}:{{ .HTTPPort }}/ks.cfg",
#    "<enter>"
#  ]
#
#  ssh_username = "ansible"
#  ssh_password = "ansible"
#  
#  # --- OPTIMISATION TIMEOUT SSH ---
#  ssh_timeout            = "60m"
#  ssh_read_write_timeout = "30m"
#  ssh_handshake_attempts = "100"
#
#  shutdown_command = "echo ansible | sudo -S shutdown -P now"
#}
#
#build {
#  sources = ["source.qemu.rhel-rke2"]
#
#  provisioner "ansible" {
#    playbook_file = "ansible/site.yml"
#    user          = "ansible"
#    use_proxy     = false
#
#    ansible_env_vars = [
#      "ANSIBLE_SSH_TRANSFER_METHOD=sftp",
#      "ANSIBLE_SSH_RETRIES=10",
#      "ANSIBLE_HOST_KEY_CHECKING=False"
#    ]
#
#    extra_arguments = [
#      "--become",
#      "-e", "is_packer=true",
#      "-e", "ansible_password=ansible",
#      "-e", "ansible_become_password=ansible",
#      # KEEP-ALIVE : Envoie un signal toutes les 15 secondes pour ne pas couper la connexion
#      "-e", "ansible_ssh_common_args='-o PubkeyAuthentication=no -o PreferredAuthentications=password -o ServerAliveInterval=15 -o ServerAliveCountMax=100 -o ControlMaster=no'"
#    ]
#  }
#}
# =============================================================================
# PACKER CONFIGURATION FOR RHEL 9.3 GOLDEN IMAGE (vSphere)
# =============================================================================

packer {
  required_plugins {
    vsphere = {
      version = ">= 1.2.0"
      source  = "github.com/hashicorp/vsphere"
    }
  }
}

# --- Variables (Corrected HCL2 Syntax) ---

variable "vcenter_server" {
  type = string
}

variable "vcenter_username" {
  type = string
}

variable "vcenter_password" {
  type      = string
  sensitive = true
}

variable "vcenter_cluster" {
  type = string
}

variable "vcenter_host" {
  type = string
}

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

variable "folder" {
  type = string
}

variable "network" {
  type    = string
  default = "VLAN_235"
}

variable "rhsm_username" {
  type = string
}

variable "rhsm_password" {
  type      = string
  sensitive = true
}

variable "proxy_url" {
  type    = string
  default = "http://10.97.243.181:808"
}

variable "iso_path" {
  type = string
}

variable "ansible_ssh_password" {
  type      = string
  sensitive = true
}

variable "builder_ip" {
  type = string
}

variable "builder_gateway" {
  type = string
}

variable "builder_dns" {
  type = string
}

# --- Source: vSphere ISO ---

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

  vm_name             = "RHEL-9.3-GOLDEN_VF"
  notes               = "Built by Packer on ${formatdate("YYYY-MM-DD", timestamp())}"
  convert_to_template = true
  guest_os_type       = "rhel8_64Guest"

  # Use Uppercase for your specific plugin version
  CPUs                = 2
  RAM                 = 4096
  RAM_reserve_all     = true
  disk_controller_type = ["pvscsi"]

  storage {
    disk_size             = 81920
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

build {
  sources = ["source.vsphere-iso.rhel93"]

  # 1. First provisioner: Fix the RHEL 9 sftp-server path
  provisioner "shell" {
    inline = [
      "sudo mkdir -p /usr/lib/",
      "sudo ln -sf /usr/libexec/openssh/sftp-server /usr/lib/sftp-server"
    ]
  }

provisioner "ansible" {
    playbook_file = "../ansible/site.yml"
    user          = "ansible"
    use_proxy     = true

    # We move the configuration into extra_arguments to be 100% sure they are applied
    extra_arguments = [
      "--extra-vars", "is_packer=true",
      "--extra-vars", "ansible_ssh_extra_args='-o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null'",
      "--extra-vars", "ansible_scp_extra_args='-O'", # FORCE LEGACY SCP (Capital O)
      "--extra-vars", "ansible_ssh_pipelining=True",
      "--extra-vars", "ansible_remote_tmp=/tmp",
      "--extra-vars", "ansible_sftp_server_binary=/usr/libexec/openssh/sftp-server",
      "--extra-vars", "rhsm_username=${var.rhsm_username}",
      "--extra-vars", "rhsm_password=${var.rhsm_password}",
      "--extra-vars", "proxy_url=${var.proxy_url}"
    ]
  }
  # 3. Third provisioner: Run your cleanup script
  provisioner "shell" {
    script = "./scripts/cleanup.sh"
  }
}
