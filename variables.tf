variable "region" {
  description = "Région AWS. AWS Academy impose généralement us-east-1."
  type        = string
  default     = "us-east-1"
}

variable "instance_type" {
  description = "Type d'instance EC2 (t2.micro autorisé sur AWS Academy)"
  type        = string
  default     = "t2.micro"
}

variable "my_ip" {
  description = "TON adresse IP publique, pour autoriser le SSH vers le Reverse Proxy. Format : x.x.x.x"
  type        = string
}

variable "db_password" {
  description = "Mot de passe de l'utilisateur applicatif MariaDB"
  type        = string
  default     = "Password123!"
  sensitive   = true
}

variable "vpc_cidr" {
  description = "CIDR du VPC"
  type        = string
  default     = "10.0.0.0/16"
}

variable "public_subnet_cidr" {
  description = "CIDR du subnet public (Reverse Proxy)"
  type        = string
  default     = "10.0.1.0/24"
}

variable "app_subnet_cidr" {
  description = "CIDR du subnet applicatif"
  type        = string
  default     = "10.0.2.0/24"
}

variable "db_subnet_cidr" {
  description = "CIDR du subnet base de données"
  type        = string
  default     = "10.0.3.0/24"
}
