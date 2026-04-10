# Terraform Deployment Environment for Course Labs

This Terraform configuration deploys a small multi‑VM environment in Azure that mirrors the structure previously used in OpenStack labs.  
It is designed so that all Ansible‑based lab tasks can be executed exactly the same way as before.


---------------------------
Security and Git Notes

This repository intentionally does NOT include:
- terraform.tfstate
- terraform.tfstate.backup
- terraform.tfvars

Terraform state files may contain sensitive information and must
never be committed.

To run this example:
1. Copy terraform.tfvars.example to terraform.tfvars
2. Edit the values for your own environment

--------------------------------------------

The environment includes:

- 1 Virtual Network
- 1 Subnet (`site-local`, CIDR: 10.0.1.0/27)
- 5 Ubuntu virtual machines:
  - `instance-<tag>-1` – public IP (HAproxy equivalent)
  - `instance-<tag>-5` – public IP (bastion equivalent)
  - `instance-<tag>-2`, `instance-<tag>-3`, `instance-<tag>-4` – internal-only
- Cloud-init user‑data support
- SSH access using your own SSH key

The purpose is to give you a fully CLI‑based workflow, avoiding the Azure Portal.

---

## 1. Prerequisites

You must have:

- **Terraform** installed  
  https://developer.hashicorp.com/terraform/downloads  
- **Azure CLI** installed  
  https://learn.microsoft.com/cli/azure/install-azure-cli  
- **SSH key tools** (included in Linux/macOS, Windows via WSL or Git Bash)


## 2. Login to Azure
Authenticate using the Azure CLI:

  $az login

If you have multiple subscriptions
  $az account set --subscription "<subscription-id>"


## 3. Generate SSH key pair ( or reuse)
Terraform will use the key for the VMS
  $ssh-keygen -t ed25519 -f ~/.ssh/azure_key

This produces:
~/.ssh/azure_key        → your private key (do not share)
~/.ssh/azure_key.pub    → your public key

Terraform will upload the public key to Azure VMs automatically.

## 4. Configure Terraform variables
Copy terraform.tfvars.example to terraform.tfvars
  cp terraform.tfvars.example terraform.tfvars
Open terraform.tfvars and edit:
  ssh_public_key = "~/.ssh/azure_key.pub"

The other variables; location and vm_size, needs to remain unchanged.
The tag variable you may change if you like, its adds a tag to your
deployed items. 

## 5. Initialize Terraform
In the project directory, run:
  $terraform init
  $terraform plan
This downloads providers and prepares Terraform for deployment.

## 6. Deploy the environment
Run:
  $terraform apply
Check the plan and approve it by typing:
yes

The deployment typically takes 2–4 minutes.

7. Retrieve public and private IP addresses
When Terraform finishes, it outputs something like:
public_ips = [
  "aa.x.x.x",
  "bb.y.y.y"
]

vm_private_ips = [
  "10.0.1.4",
  "10.0.1.7",
  "10.0.1.6",
  "10.0.1.8",
  "10.0.1.5",

]

The order in the 'vm_private_ips' is 1, 2, 3, 4, and 5. 



The two public IPs correspond to:
  instance-<tag>-1
  instance-<tag>-5

All VMs get internal IPs automatically.

## 8. Connect via SSH
## 8.1 Direct SSH (machines with public IPs)
  $ssh -i ~/.ssh/azure_key ubuntu@<public-ip>

## 8.2 SSH to internal machines using the bastion VM
Example:
  $ssh -i ~/.ssh/azure_key -J ubuntu@<public-ip-of-instance-5> ubuntu@<private-ip>
This is equivalent to OpenStack floating‑IP + ProxyCommand usage.


---- THIS is not covered here. 
## 9. Running Ansible
Once the environment is deployed and reachable:
  ansible-playbook -i hosts site.yaml
Make sure your SSH config or --ssh-common-args setup matches your key and jump host.
 ansible-playbook -i hosts --ssh-common-args "-F <yoursshconfig>" site.yaml 

## 10. Remove the environment
When you are done, destroy all Azure resources with:
  terraform destroy
Confirm with:
  yes

This cleans up your entire deployment.

## Troubleshooting
SSH: Permission denied
  Check you are using the correct key:
    ssh -i ~/.ssh/azure_key ubuntu@<ip>
  Fix permissions:
    chmod 600 ~/.ssh/azure_key

Azure login or subscription issues
Verify your account:
  az account show
If needed:
  az login
  az account set --subscription "<subscription-id>"

Terraform errors
Run validation:
  terraform validate
  terraform plan
This helps locate missing variables or syntax issues.

Cannot SSH to internal VMs
You must use the bastion VM:
  ssh -i ~/.ssh/azure_key -J ubuntu@<public-ip-bastion> ubuntu@<private-ip>

Public IP not responding
Azure public IPs may take 10–30 seconds to fully attach.
Try again shortly.

Good luck!
If anything breaks, carefully read the error messages — they are usually very specific in Terraform.
