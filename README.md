# TP AWS — Architecture 3-tiers avec Terraform

Déploiement d'une application web 3-tiers sur AWS avec Terraform :
**Reverse Proxy** (public) → **Application** (privé) → **Base de données MariaDB** (privé).

## Architecture

```
Internet
   │  HTTP/HTTPS
   ▼
Reverse Proxy (Nginx)   subnet-public 10.0.1.0/24   IP publique
   │  HTTP :8080
   ▼
Application Web         subnet-app    10.0.2.0/24   privé
   │  MariaDB :3306
   ▼
Database (MariaDB)      subnet-db     10.0.3.0/24   privé
```

## Ressources créées

1 VPC · 3 subnets · 1 Internet Gateway · 1 NAT Gateway · 2 tables de routage ·
3 Security Groups · 3 instances EC2 (Ubuntu 22.04, t2.micro).

> Le NAT Gateway permet aux subnets privés (app/db) d'accéder à Internet
> pour installer leurs paquets, sans être exposés en entrée.

## Flux réseau (principe du moindre privilège)

| Source        | Destination   | Port | Autorisé |
|---------------|---------------|------|----------|
| Internet      | Reverse Proxy | 80/443 | oui |
| Ton poste     | Reverse Proxy | 22   | oui |
| Reverse Proxy | Application   | 8080 | oui |
| Application   | Database      | 3306 | oui |
| Internet      | Application / Database | * | **non** |

## Prérequis

- Compte AWS (testé sur AWS Academy Learner Lab).
- Terraform >= 1.3.
- Identifiants AWS exportés en variables d'environnement.

## Utilisation

```bash
# 1. Exporter les identifiants du lab (AWS Academy > AWS Details > AWS CLI)
export AWS_ACCESS_KEY_ID="..."
export AWS_SECRET_ACCESS_KEY="..."
export AWS_SESSION_TOKEN="..."

# 2. Renseigner son IP publique dans terraform.tfvars

# 3. Déploiement
terraform init
terraform plan
terraform apply

# 4. Récupérer les sorties
terraform output
```

## Connexion

```bash
# Reverse Proxy (public)
ssh -i aws-key.pem ubuntu@<proxy_public_ip>

# Rebond vers l'application (depuis le proxy)
ssh ubuntu@<app_private_ip>

# Rebond vers la base (depuis l'app)
ssh ubuntu@<db_private_ip>
```

## Nettoyage

```bash
terraform destroy
```

## Notes AWS Academy

- Région imposée : **us-east-1**.
- Les identifiants sont **temporaires** et expirent à la fin de la session du lab : les ré-exporter si besoin.
- La clé SSH est générée par Terraform et **ne doit jamais être poussée** sur le repo (voir `.gitignore`).
