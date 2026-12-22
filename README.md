# 🚀 SRM DevOps Platform — Infrastructure as Code & Kubernetes On-Premise

[![RHEL](https://img.shields.io/badge/OS-RHEL%209.3-EE0000?logo=redhat&logoColor=white)](https://www.redhat.com/)
[![Packer](https://img.shields.io/badge/Packer-1.15.4-02A8EF?logo=packer&logoColor=white)](https://www.packer.io/)
[![Terraform](https://img.shields.io/badge/Terraform-1.15.6-7B42BC?logo=terraform&logoColor=white)](https://www.terraform.io/)
[![Ansible](https://img.shields.io/badge/Ansible-8.7.0-EE0000?logo=ansible&logoColor=white)](https://www.ansible.com/)
[![RKE2](https://img.shields.io/badge/Kubernetes-RKE2%20v1.34.8-326CE5?logo=kubernetes&logoColor=white)](https://docs.rke2.io/)
[![ArgoCD](https://img.shields.io/badge/GitOps-Argo%20CD%205.52.2-EF7B4D?logo=argo&logoColor=white)](https://argo-cd.readthedocs.io/)

> **Automatisation de bout en bout du cycle de vie de l'infrastructure et du déploiement applicatif sur site (On-Premise)** au sein de la **Société Régionale Multiservices Casablanca-Settat (SRM-CS)** — Direction des Systèmes d'Information et de la Transformation Digitale (DSITD).

---

## 📋 Table des matières

- [Contexte & Objectifs](#-contexte--objectifs)
- [Architecture de la solution](#-architecture-de-la-solution)
- [Stack Technique](#-stack-technique)
- [Structure du dépôt](#-structure-du-dépôt)
- [Matrice des flux réseau](#-matrice-des-flux-réseau)
- [Guide de déploiement](#-guide-de-déploiement)
- [Résultats & Performances](#-résultats--performances)
- [Sécurité & Bonnes pratiques](#-sécurité--bonnes-pratiques)
- [Perspectives d'évolution](#-perspectives-dévolution)
- [Auteurs & Encadrement](#-auteurs--encadrement)

---

## 🎯 Contexte & Objectifs

Dans le cadre de la modernisation de l'infrastructure informatique de la **SRM-CS**, les processus initiaux de création de serveurs et de déploiement reposaient sur des opérations manuelles ou des scripts hétérogènes, générant des délais élevés (*time-to-market*), des dérives de configuration (*configuration drift*) et un manque de reproductibilité.

Ce projet met en œuvre une **plateforme DevOps souveraine (On-Premise), hautement disponible et 100 % Infrastructure as Code (IaC)** pilotée depuis un point d'entrée unique (**Jumpbox**), fonctionnant en environnement contraint (proxy d'entreprise & mode hors-ligne).

### Objectifs clés atteints
- **Standardisation OS :** Génération automatisée d'une *Golden Image* RHEL 9.3 prête pour Kubernetes directement convertie en template VMware vSphere.
- **Provisionnement rapide :** Clonage et personnalisation réseau automatisés des nœuds virtuels via Terraform.
- **Conformité & Durcissement :** Configuration système idempotente via Ansible (noyau, swap, NTP, SSH, prérequis stockage).
- **Orchestration Haute Disponibilité :** Déploiement hors-ligne d'un cluster Kubernetes **RKE2** multi-masters (quorum `etcd` sur 3 nœuds).
- **Services Cloud-Native & GitOps :** Déploiement automatisé via Helm du stockage distribué (**Longhorn**), du contrôleur GitOps (**Argo CD**) et de la passerelle API (**Kong**).

---

## 🏗️ Architecture de la solution

L'infrastructure repose sur une architecture modulaire en **quatre couches superposées**, orchestrée de bout en bout par le script Python `deploy.py` depuis la Jumpbox (`poc-master1`) :

```text
┌─────────────────────────────────────────────────────────────────────────┐
│                    POSTE D'ADMINISTRATION (JUMPBOX)                     │
│        Python 3 • Git • Packer • Terraform • Ansible • Helm • kubectl   │
└────────────────────────────────────┬────────────────────────────────────┘
                                     │
         ┌───────────────────────────┼───────────────────────────┐
         ▼                           ▼                           ▼
┌─────────────────┐       ┌─────────────────────┐       ┌─────────────────┐
│   COUCHE 1      │       │      COUCHE 2       │       │    COUCHE 3     │
│  Golden Image   │──────▶│   Provisionnement   │──────▶│  Orchestration  │
│  Packer + KS    │       │  Terraform + Ansible│       │  RKE2 (Offline) │
│ (Template RHEL9)│       │  (vSphere / VLAN235)│       │ (3 Masters HA)  │
└─────────────────┘       └─────────────────────┘       └────────┬────────┘
                                                                 │
                                                                 ▼
                                                        ┌─────────────────┐
                                                        │    COUCHE 4     │
                                                        │ Services DevOps │
                                                        │ Longhorn • Kong │
                                                        │    Argo CD      │
                                                        └─────────────────┘
```

### Topologie du cluster (VLAN 235 — `10.97.235.0/26`)
- **Plan de contrôle & `etcd` (HA) :** `poc-master1` (Jumpbox + Master initial), `poc-master2`, `poc-master3` (VIP API : `10.97.235.10`).
- **Nœuds de travail (Workers) :** `poc-worker1` (`10.97.235.23`), `poc-worker2` (`10.97.235.24`), `poc-worker3` (`10.97.235.25`).

---

## 🛠️ Stack Technique

| Couche / Domaine | Technologie | Version | Rôle |
| :--- | :--- | :--- | :--- |
| **Virtualisation** | VMware vSphere / vCenter | `dcvcenter.lydec.wnet` | Hyperviseur cible et hébergement des VMs |
| **Système d'exploitation** | Red Hat Enterprise Linux (RHEL) | `9.3` | OS de base des nœuds du cluster |
| **Image Builder** | HashiCorp Packer + Kickstart | `1.15.4` | Création automatisée de la Golden Image (`vsphere-iso` / `qemu`) |
| **IaC / Provisioning** | HashiCorp Terraform | `1.15.6` | Provisionnement des VMs workers (provider vSphere `2.12.0`) |
| **Configuration Management** | Ansible (`ansible-core`) | `8.7.0` (`2.15.13`) | Durcissement OS, installation RKE2 offline et déploiement Helm |
| **Orchestration** | Rancher Kubernetes Engine 2 (RKE2) | `v1.34.8+rke2r1` | Distribution Kubernetes sécurisée déployée hors-ligne |
| **Stockage Persistant** | Longhorn | `1.6.0` | Stockage bloc distribué et répliqué (StorageClass par défaut) |
| **Déploiement Continu** | Argo CD | `5.52.2` | Contrôleur GitOps pour la synchronisation applicative |
| **API Gateway / Ingress** | Kong (mode DB-less) | `2.33.0` | Gestion des API et contrôleur d'Ingress |
| **Orchestration & Gestion** | Python 3 / Git / Jira | Git `2.52.0` | Script maître `deploy.py`, versionnement et suivi Agile (EPICs) |

---

## 📂 Structure du dépôt

```text
srm-devops-platform/
├── deploy.py                           # Orchestrateur principal (Packer -> Terraform -> SSH -> Ansible)
├── packer/                             # Couche 1 : Construction de la Golden Image
│   ├── rhel93.pkr.hcl                  # Template Packer (builder vsphere-iso)
│   ├── rhel-build.pkr.hcl              # Template Packer (builder QEMU local)
│   ├── http/
│   │   └── ks.cfg                      # Fichier Kickstart d'installation sans interaction
│   ├── iso/
│   │   └── rhel-9.3-x86_64-dvd.iso     # Image ISO source (non versionnée)
│   └── scripts/
│       └── cleanup.sh                  # Nettoyage pré-clonage (RHSM, machine-id, clés SSH, RKE2)
├── terraform/                          # Couche 2 : Provisionnement VMware vSphere
│   ├── provider.tf                     # Configuration du provider VMware vSphere
│   ├── variables.tf                    # Variables d'infrastructure et secrets
│   └── main.tf                         # Clonage des workers et personnalisation réseau (IP statiques)
├── ansible/                            # Couches 2, 3 & 4 : Configuration, RKE2 & Services
│   ├── ansible.cfg                     # Configuration globale Ansible
│   ├── site.yml                        # Playbook de déploiement initial des masters
│   ├── site_vm.yml                     # Playbook post-Terraform (clustering workers + apps)
│   ├── poc-rke2.kubeconfig             # Fichier kubeconfig généré et adapté pour la Jumpbox
│   ├── inventory/
│   │   └── hosts.yml                   # Inventaire structuré (masters, workers, rke2_primary_master)
│   ├── group_vars/
│   │   └── all.yml                     # Variables globales (proxy, RHSM, VIP API, CIDR, versions)
│   ├── charts/                         # Charts Helm embarqués pour déploiement hors-ligne
│   │   ├── argo-cd-5.52.2.tgz
│   │   ├── kong-2.33.0.tgz
│   │   └── longhorn-1.6.0.tgz
│   ├── prerequis/artifacts/            # Binaires et tarballs RKE2 / Packer pour installation offline
│   │   ├── install-rke2.sh
│   │   ├── rke2.linux-amd64.tar.gz
│   │   ├── rke2-images.linux-amd64.tar.gz
│   │   └── sha256sum-amd64.txt
│   └── roles/
│       ├── common/                     # Prérequis OS, modules kernel, désactivation swap, SSH, NTP
│       ├── install-rke2/               # Déploiement cluster RKE2 HA hors-ligne & config.yaml.j2
│       ├── install-longhorn/           # Déploiement Helm du stockage distribué
│       ├── install-argocd/             # Déploiement Helm d'Argo CD (NodePort)
│       └── install-apim/               # Déploiement Helm de Kong API Gateway (DB-less)
└── docs/                               # Documentation technique et architecture
```

---

## 🔒 Matrice des flux réseau

| Port | Protocole | Source | Destination | Usage |
| :--- | :--- | :--- | :--- | :--- |
| **22** | TCP | Jumpbox | Nœuds RHEL (Masters & Workers) | Administration SSH et exécution des playbooks Ansible |
| **443** | TCP | Jumpbox | vCenter (`dcvcenter.lydec.wnet`) | Appels API vSphere par Packer et Terraform |
| **6443** | TCP | Jumpbox / Nœuds | Cluster RKE2 (API Server) | Communication `kubectl`, Helm et composants Kubernetes |
| **9345** | TCP | Nœuds RKE2 | `poc-master1` | Enregistrement et jonction des nœuds au cluster RKE2 |
| **2379-2380**| TCP | Nœuds Master | Nœuds Master | Communication interne et quorum de la base distribuée `etcd` |
| **10250** | TCP | Nœuds Master | Nœuds Master / Worker | Métriques et journaux Kubelet |
| **8707** | TCP | VM en cours de build | Jumpbox | Serveur HTTP temporaire Packer délivrant `ks.cfg` |

---

## 🚀 Guide de déploiement

### 1. Prérequis sur la Jumpbox
- Accès au proxy d'entreprise configuré (`http_proxy` / `https_proxy`).
- Outils installés : `python3`, `git`, `ansible` (8.7.0), `packer` (1.15.4), `terraform` (1.15.6), `helm` et `kubectl`.
- Clé SSH RSA 4096 bits générée (`~/.ssh/id_rsa`) et artefacts hors-ligne placés dans `ansible/prerequis/artifacts/` et `packer/iso/`.

### 2. Configuration des variables
Renseigner les paramètres de l'environnement (vCenter, RHSM, token RKE2, proxy) dans :
- `ansible/group_vars/all.yml`
- `terraform/variables.tf`

### 3. Déploiement initial du plan de contrôle (Masters)
Exécuter le playbook principal pour configurer l'OS des masters et initialiser le cluster RKE2 HA :
```bash
cd ansible
ansible-playbook -i inventory/hosts.yml site.yml
```

### 4. Industrialisation complète (Golden Image + Workers + Services)
Lancer l'orchestrateur Python à la racine du dépôt :
```bash
python3 deploy.py
```
Le script exécute séquentiellement :
1. **Prompt interactif :** Saisie du nom du template vSphere, vCPUs, RAM et taille disque.
2. **Packer Build (`vsphere-iso`) :** Installation automatisée RHEL 9.3 via Kickstart, *baking* Ansible, nettoyage (`cleanup.sh`) et conversion en modèle vCenter.
3. **Terraform Apply :** Clonage parallèle de 3 nœuds workers avec configuration IP statique sur le `VLAN_235`.
4. **Nettoyage SSH :** Mise à jour automatique de `~/.ssh/known_hosts` pour les nouvelles empreintes hôtes.
5. **Ansible Clustering (`site_vm.yml`) :** Jonction des workers au cluster RKE2 et déploiement des charts Helm (**Longhorn**, **Argo CD**, **Kong**).

### 5. Vérification du cluster
```bash
export KUBECONFIG=~/srm-devops-platform/ansible/poc-rke2.kubeconfig
kubectl get nodes -o wide
kubectl get namespaces
```

---

## 📊 Résultats & Performances

| Métrique / Livrable | Résultat obtenu | Détails techniques |
| :--- | :--- | :--- |
| **Build Golden Image (`vsphere-iso`)** | **12 min 08 s** | Création directe du template dans vCenter sans import intermédiaire (`failed=0`) |
| **Build Golden Image (`QEMU`)** | **14 min 52 s** | Validation locale préalable au format QCOW2/VMDK |
| **Provisionnement de 3 VMs Workers** | **1 min 24 s** | Clonage parallèle et attribution IP via Terraform (`3 added, 0 changed, 0 destroyed`) |
| **Haute Disponibilité Kubernetes** | **Opérationnelle** | 3 nœuds `control-plane,etcd` à l'état `Ready` (RKE2 `v1.34.8+rke2r1`) |
| **Services Cloud-Native** | **Actifs** | Namespaces `longhorn-system`, `argocd` et `apim` déployés et idempotents |

---

## 🛡️ Sécurité & Bonnes pratiques

- **Idempotence garantie :** Tous les rôles Ansible (`common`, `install-rke2`, `install-longhorn`, `install-argocd`, `install-apim`) sont rejouables sans effet de bord.
- **Préparation système Kubernetes :** Désactivation du swap, chargement persistant des modules noyau (`overlay`, `br_netfilter`, `iscsi_tcp`), réglage `sysctl` (`net.ipv4.ip_forward=1`, `fs.inotify.max_user_watches=524288`) et synchronisation horaire stricte via `chrony`.
- **Hygiène des clones :** Le script `cleanup.sh` purge systématiquement `/etc/machine-id`, les clés d'hôte SSH, les règles udev réseau, l'enregistrement RHSM et l'identité locale de l'agent RKE2 avant la conversion en modèle.
- **Traçabilité Agile :** Chaque commit Git est référencé sur son EPIC et ticket Jira correspondant (`EPIC3-T2`, `EPIC3-T4`, etc.).

---

## 🔮 Perspectives d'évolution

- [ ] **Gestion des secrets :** Chiffrement des identifiants vCenter, RHSM et du token RKE2 via **Ansible Vault**.
- [ ] **Durcissement Production (Hardening) :** Réactivation de `firewalld` avec règles granulaires, passage de SELinux en mode `enforcing`, hachage des mots de passe Kickstart et désactivation complète de `PasswordAuthentication` SSH.
- [ ] **Modularisation Terraform :** Découpage en modules réutilisables, stockage distant du `tfstate` et séparation des environnements (`Dev`, `Staging`, `Prod`).
- [ ] **CI/CD & GitOps applicatif :** Automatisation de la chaîne via **GitLab CI/CD** et déploiement continu des applications métier via **Argo CD**.
- [ ] **Observabilité :** Déploiement de la stack **Prometheus / Grafana** en exploitant les métriques `etcd` déjà exposées (`etcd-expose-metrics: true`).

---

## 👥 Auteurs & Encadrement

- **Réalisé par :**
  - **Ismail Mouass** — Élève Ingénieur en Génie Informatique, IA et Confiance Numérique (3IACN), ENSA de Fès
  - **Ayman Lebbar** — Élève Ingénieur en Génie Informatique, IA et Confiance Numérique (3IACN), ENSA de Fès
- **Organisme d'accueil :** Société Régionale Multiservices Casablanca-Settat (SRM-CS) — *Service Administration des Systèmes (DSITD)*
- **Encadrement :**
  - *Encadrants professionnels :* M. El Mehdi Benkhaldoun & M. Mouad Chorti
  - *Encadrant pédagogique :* Pr. Younes Balboul (ENSA de Fès)