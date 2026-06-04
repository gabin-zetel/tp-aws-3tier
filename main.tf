###############################################################################
# Clé SSH générée par Terraform
###############################################################################
resource "tls_private_key" "ssh" {
  algorithm = "RSA"
  rsa_bits  = 4096
}

resource "aws_key_pair" "key" {
  key_name   = "aws-key-3tier"
  public_key = tls_private_key.ssh.public_key_openssh
}

resource "local_sensitive_file" "private_key" {
  content         = tls_private_key.ssh.private_key_pem
  filename        = "${path.module}/aws-key.pem"
  file_permission = "0600"
}

###############################################################################
# Image Ubuntu 22.04 (Canonical)
###############################################################################
data "aws_ami" "ubuntu" {
  most_recent = true
  owners      = ["099720109477"] # Canonical

  filter {
    name   = "name"
    values = ["ubuntu/images/hvm-ssd/ubuntu-jammy-22.04-amd64-server-*"]
  }
  filter {
    name   = "virtualization-type"
    values = ["hvm"]
  }
}

###############################################################################
# VPC + subnets
###############################################################################
resource "aws_vpc" "main" {
  cidr_block           = var.vpc_cidr
  enable_dns_support   = true
  enable_dns_hostnames = true
  tags                 = { Name = "vpc-cloudlab" }
}

resource "aws_subnet" "public" {
  vpc_id            = aws_vpc.main.id
  cidr_block        = var.public_subnet_cidr
  availability_zone = "${var.region}a"
  tags              = { Name = "subnet-public" }
}

resource "aws_subnet" "app" {
  vpc_id            = aws_vpc.main.id
  cidr_block        = var.app_subnet_cidr
  availability_zone = "${var.region}a"
  tags              = { Name = "subnet-app" }
}

resource "aws_subnet" "db" {
  vpc_id            = aws_vpc.main.id
  cidr_block        = var.db_subnet_cidr
  availability_zone = "${var.region}a"
  tags              = { Name = "subnet-db" }
}

###############################################################################
# Internet Gateway + NAT Gateway
###############################################################################
resource "aws_internet_gateway" "igw" {
  vpc_id = aws_vpc.main.id
  tags   = { Name = "igw-cloudlab" }
}

# IP élastique pour le NAT
resource "aws_eip" "nat" {
  domain = "vpc"
  tags   = { Name = "eip-nat" }
}

# NAT Gateway dans le subnet public (permet aux subnets privés de faire apt update)
resource "aws_nat_gateway" "nat" {
  allocation_id = aws_eip.nat.id
  subnet_id     = aws_subnet.public.id
  tags          = { Name = "nat-cloudlab" }
  depends_on    = [aws_internet_gateway.igw]
}

###############################################################################
# Tables de routage
###############################################################################
# Publique : vers Internet via l'IGW
resource "aws_route_table" "public" {
  vpc_id = aws_vpc.main.id
  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.igw.id
  }
  tags = { Name = "rt-public" }
}

resource "aws_route_table_association" "public" {
  subnet_id      = aws_subnet.public.id
  route_table_id = aws_route_table.public.id
}

# Privée : vers Internet via le NAT (pour app + db)
resource "aws_route_table" "private" {
  vpc_id = aws_vpc.main.id
  route {
    cidr_block     = "0.0.0.0/0"
    nat_gateway_id = aws_nat_gateway.nat.id
  }
  tags = { Name = "rt-private" }
}

resource "aws_route_table_association" "app" {
  subnet_id      = aws_subnet.app.id
  route_table_id = aws_route_table.private.id
}

resource "aws_route_table_association" "db" {
  subnet_id      = aws_subnet.db.id
  route_table_id = aws_route_table.private.id
}

###############################################################################
# Security Groups
###############################################################################
# Reverse Proxy : 80/443 depuis Internet, 22 depuis ton IP
resource "aws_security_group" "proxy" {
  name        = "proxy-sg"
  description = "Reverse proxy - HTTP/HTTPS public, SSH depuis mon IP"
  vpc_id      = aws_vpc.main.id

  ingress {
    description = "HTTP"
    from_port   = 80
    to_port     = 80
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }
  ingress {
    description = "HTTPS"
    from_port   = 443
    to_port     = 443
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }
  ingress {
    description = "SSH depuis mon IP"
    from_port   = 22
    to_port     = 22
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }
  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
  tags = { Name = "sg-proxy" }
}

# Application : 8080 et 22 uniquement depuis le SG du proxy
resource "aws_security_group" "app" {
  name        = "app-sg"
  description = "Application - 8080 et SSH depuis le proxy uniquement"
  vpc_id      = aws_vpc.main.id

  ingress {
    description     = "App depuis le proxy"
    from_port       = 8080
    to_port         = 8080
    protocol        = "tcp"
    security_groups = [aws_security_group.proxy.id]
  }
  ingress {
    description     = "SSH depuis le proxy"
    from_port       = 22
    to_port         = 22
    protocol        = "tcp"
    security_groups = [aws_security_group.proxy.id]
  }
  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
  tags = { Name = "sg-app" }
}

# Database : 3306 et 22 uniquement depuis le SG de l'app
resource "aws_security_group" "db" {
  name        = "db-sg"
  description = "Base de donnees - 3306 et SSH depuis app uniquement"
  vpc_id      = aws_vpc.main.id

  ingress {
    description     = "MariaDB depuis app"
    from_port       = 3306
    to_port         = 3306
    protocol        = "tcp"
    security_groups = [aws_security_group.app.id]
  }
  ingress {
    description     = "SSH depuis app"
    from_port       = 22
    to_port         = 22
    protocol        = "tcp"
    security_groups = [aws_security_group.app.id]
  }
  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
  tags = { Name = "sg-db" }
}

###############################################################################
# Instances EC2
###############################################################################
# Database (subnet privé, pas d'IP publique)
resource "aws_instance" "db" {
  ami                    = data.aws_ami.ubuntu.id
  instance_type          = var.instance_type
  subnet_id              = aws_subnet.db.id
  vpc_security_group_ids = [aws_security_group.db.id]
  key_name               = aws_key_pair.key.key_name

  user_data = templatefile("${path.module}/userdata-db.sh.tftpl", {
    db_password = var.db_password
  })

  tags       = { Name = "ec2-db" }
  depends_on = [aws_route_table_association.db]
}

# Application (subnet privé, pas d'IP publique)
resource "aws_instance" "app" {
  ami                    = data.aws_ami.ubuntu.id
  instance_type          = var.instance_type
  subnet_id              = aws_subnet.app.id
  vpc_security_group_ids = [aws_security_group.app.id]
  key_name               = aws_key_pair.key.key_name

  user_data = file("${path.module}/userdata-app.sh")

  tags       = { Name = "ec2-app" }
  depends_on = [aws_route_table_association.app]
}

# Reverse Proxy (subnet public, IP publique)
resource "aws_instance" "proxy" {
  ami                         = data.aws_ami.ubuntu.id
  instance_type               = var.instance_type
  subnet_id                   = aws_subnet.public.id
  vpc_security_group_ids      = [aws_security_group.proxy.id]
  key_name                    = aws_key_pair.key.key_name
  associate_public_ip_address = true

  user_data = templatefile("${path.module}/userdata-proxy.sh.tftpl", {
    app_ip = aws_instance.app.private_ip
  })

  tags = { Name = "ec2-proxy" }
}
