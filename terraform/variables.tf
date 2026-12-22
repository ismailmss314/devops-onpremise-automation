variable "vsphere_user" {
  type        = string
  description = "Utilisateur pour la connexion vCenter"
}

variable "vsphere_password" {
  type        = string
  description = "Mot de passe vCenter"
  sensitive   = true
}

variable "vsphere_server" {
  type        = string
  description = "Adresse IP ou FQDN du vCenter"
}

variable "datacenter" {
  type        = string
  description = "Nom du Datacenter vSphere"
}

variable "datastore" {
  type        = string
  description = "Nom du Datastore pour le stockage des VMs"
}

variable "resource_pool" {
  type        = string
  description = "Chemin du Resource Pool ou du Cluster (ex: Cluster/Resources)"
}

variable "network" {
  type        = string
  description = "Nom du port group réseau (ex: VM Network)"
}

variable "template_name" {
  type        = string
  description = "Nom du template créé avec Packer"
}

# --- Variables transmises par le script Python ---

variable "vm_cpus" {
  type        = number
  description = "Nombre de CPUs pour les workers"
}

variable "vm_ram" {
  type        = number
  description = "Mémoire RAM en MB pour les workers"
}
