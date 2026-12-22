import subprocess
import sys
import os
import time

def run_command(step, cmd, cwd=None):
    print(f"\n{'='*20}\n>>> ÉTAPE : {step}\n{'='*20}")
    try:
        # shell=False est plus sûr. On capture la sortie en temps réel.
        process = subprocess.Popen(cmd, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True, cwd=cwd)
        for line in process.stdout:
            print(line, end="")
        process.wait()
        if process.returncode != 0:
            print(f"\n[ERREUR FATALE] L'étape {step} a échoué.")
            sys.exit(1)
    except Exception as e:
        print(f"Erreur système : {e}")
        sys.exit(1)

def clean_ssh_keys(ips):
    """
    Supprime les anciennes clés d'hôte et enregistre les nouvelles 
    pour éviter l'erreur 'REMOTE HOST IDENTIFICATION HAS CHANGED'.
    """
    print(f"\n{'='*20}\n>>> ÉTAPE : NETTOYAGE DES CLÉS SSH\n{'='*20}")
    known_hosts = os.path.expanduser("~/.ssh/known_hosts")
    
    for ip in ips:
        print(f"-> Nettoyage de l'IP : {ip}")
        # 1. Supprimer l'ancienne entrée pour cette IP
        subprocess.run(["ssh-keygen", "-f", known_hosts, "-R", ip], stderr=subprocess.DEVNULL, stdout=subprocess.DEVNULL)
        
        # 2. Récupérer la nouvelle clé (avec plusieurs tentatives car la VM démarre)
        success = False
        for i in range(10): # Tentatives pendant 50 secondes max
            # On utilise ssh-keyscan pour récupérer la signature du serveur
            result = subprocess.run(f"ssh-keyscan -H {ip} >> {known_hosts}", shell=True, stderr=subprocess.DEVNULL, stdout=subprocess.DEVNULL)
            if result.returncode == 0:
                print(f"   [OK] Nouvelle signature enregistrée pour {ip}")
                success = True
                break
            else:
                print(f"   [...] Attente du service SSH sur {ip} (tentative {i+1}/10)...")
                time.sleep(5)
        
        if not success:
            print(f"   [ATTENTION] Impossible de joindre {ip} via SSH. Ansible risque d'échouer.")

def main():
    # --- 1. COLLECTE DES INFOS ---
    print("--- CONFIGURATION DU DÉPLOIEMENT ---")
    t_name = input("1. Nom de la Template (ex: rke2-gold-93) : ")
    t_cpu  = input("2. Nombre de CPUs (ex: 4) : ")
    t_ram  = input("3. Mémoire RAM en MB (ex: 8192) : ")
    t_disk_gb = input("4. Taille Disque en GB (ex: 100) : ")

    # Conversion Disk GB en MB pour Packer
    t_disk_mb = int(t_disk_gb) * 1024
    api_vip = "10.0.0.100"
    worker_ips = ["10.97.235.23", "10.97.235.24", "10.97.235.25"]

    # --- 2. PHASE PACKER (BAKING) ---
    # Note : Commentez la ligne run_command ci-dessous si vous voulez sauter Packer
    packer_cmd = [
        "packer", "build",
        "-var-file=vars.pkrvars.hcl",
        "-var", f"template_name={t_name}",
        "-var", f"num_cpus={t_cpu}",
        "-var", f"ram_mb={t_ram}",
        "-var", f"disk_size_mb={t_disk_mb}",
        "rhel93.pkr.hcl"
    ]
#    run_command("PACKER BUILD", packer_cmd, cwd="packer")

    # --- 3. PHASE TERRAFORM (INFRASTRUCTURE) ---
    tf_cmd = [
        "terraform", "-chdir=terraform", "apply", "-auto-approve",
        "-var", f"template_name={t_name}",
        "-var", f"vm_cpus={t_cpu}",
        "-var", f"vm_ram={t_ram}"
    ]
    run_command("TERRAFORM APPLY", tf_cmd)

    # --- NOUVEAU : NETTOYAGE DES CLÉS SSH ---
    # Indispensable car Terraform recrée les VMs avec les mêmes IPs
    clean_ssh_keys(worker_ips)

    # --- 4. PHASE ANSIBLE (CONFIGURATION) ---
    ansible_cmd = [
        "ansible-playbook",
        "-i", "ansible/inventory/hosts.yml",
        "ansible/site_vm.yml",
        "-e", f"api_vip={api_vip}"
    ]
    run_command("ANSIBLE CLUSTER DEPLOY", ansible_cmd)

    print("\n" + "#"*40)
    print(" DÉPLOIEMENT TERMINÉ AVEC SUCCÈS")
    print(f" Template créée : {t_name}")
    print(f" Noeuds déployés : 3 Workers (IP .23 à .25)")
    print("#"*40)

if __name__ == "__main__":
    main()
