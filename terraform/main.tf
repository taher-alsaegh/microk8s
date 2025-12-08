terraform {
  required_version = ">= 1.5.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }
}

provider "aws" {
  region = var.aws_region
}

########################
# Netzwerk (VPC, Subnet, Routing)
########################

resource "aws_vpc" "main" {
  cidr_block           = var.vpc_cidr
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = {
    Name = "k8s-vpc"
  }
}

resource "aws_internet_gateway" "igw" {
  vpc_id = aws_vpc.main.id

  tags = {
    Name = "k8s-igw"
  }
}

resource "aws_subnet" "main" {
  vpc_id                  = aws_vpc.main.id
  cidr_block              = var.subnet_cidr
  map_public_ip_on_launch = false

  tags = {
    Name = "k8s-subnet"
  }
}

resource "aws_route_table" "public" {
  vpc_id = aws_vpc.main.id

  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.igw.id
  }

  tags = {
    Name = "k8s-rt-public"
  }
}

resource "aws_route_table_association" "public_assoc" {
  subnet_id      = aws_subnet.main.id
  route_table_id = aws_route_table.public.id
}

########################
# Security Group
########################

resource "aws_security_group" "k8s" {
  name        = "k8s-sg"
  description = "Allow internal subnet traffic and SSH from anywhere"
  vpc_id      = aws_vpc.main.id

  # Alles im Subnetz erlauben
  ingress {
    description = "Allow all traffic within subnet"
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = [var.subnet_cidr]
  }

  # SSH von außen (0.0.0.0/0)
  ingress {
    description = "Allow SSH from anywhere"
    from_port   = 22
    to_port     = 22
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  # Ausgehend alles offen
  egress {
    description = "Allow all outbound traffic"
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = {
    Name = "k8s-sg"
  }
}

########################
# Cloud-init
########################

locals {
  cloud_init = <<EOF
#cloud-config
# source: https://thenewstack.io/deploy-a-kubernetes-cluster-on-ubuntu-server-with-microk8s/
users:
  - name: ubuntu
    sudo: ALL=(ALL) NOPASSWD:ALL
    groups: users, admin, microk8s
    home: /home/ubuntu
    shell: /bin/bash
    ssh_authorized_keys:
      - ssh-rsa AAAAB3NzaC1yc2EAAAADAQABAAABAQCUBo+qnNu5xxM9vfz4C04M36FHxHNrEMdm5TkFj1/SfVtqunlUOeMpu7nFCZZKnX8HYwf/MkjcBiTYAgncxku8grwl6XuW/pcvmb6/ghSIaw4xtRRSzit7omqJ5d8kXB3+Nd1aaMHsjfly4nkaqswhySVXQqr8Hw6DbWVw8jLLVKEE+5NZHY33hJkhJwK4blCllsGpmQaKi1qxjsN0hZOWNK01iJAydwD8t2xJ0NOYbq8Qas5IyPnRN7SPxvEhIP6WLQ6Ym6Dmf8FwNW1cHLTKabgjzt5f/HKUkKS89dPd3fn4nnFli1BOMECGUIvVlOw2pQNri7+04OOfn2FGlqr5 teacher
      - ssh-rsa AAAAB3NzaC1yc2EAAAADAQABAAACAQDAVEBV2mzfhtmgBrstOanSbtPG52RskM+cIuuXbXx6uRnxZwXKa93OyaTfh5cYcfLgKevtyQtVBl1p5DxkDl7fQtPSh9s2Gt7vvkkJKC4wIbJFwTRq0C/btmjhm1RS39z9T5q93o8chScRBn7tmMVxQveeFvhmuGBwzyjZ/Qs+v05nZzlS1mVQ7sv/QVTM6TB62qkhxv2yirlTIDmyMBjiQqnouxYZJj/5GK/ICyH6b516mADM9eMOkLGHe1q/GcF8pEtDru+P2fxuoBSEUBzDaMWga1XpE/JjDo43WlHYK8/b/sL47DvVfchIxrTPAELZh3+krrZtxY4wcM/wI252oLAZUPoYq8Jxa7ItTvfqP5xuDEcANdLdiY8hL4xjjNeRITNEevnCBzfYPfhpNu7pr5deHYUOobP4KIFj5MSYJcECLSJ2JjQBHgyIknV9i1deKaaWXT/Cm2oQcW+66ry8/pjFtR1oXbLqzv6J/UBr8Byj/CmTh/j7juq8Z8mGhauTFiFsHSjV4YkjPS6VuMiD8IhVRZNxagVslZ7KXnOpB/Xte2khNiAMzzSLi2YO7+vRAn0UKHpvzu095QNzlWv13U3zZ3ZMB3K5qOPzPpwmLMUxInJn/UnMAyh2c5BQSTRW6XiR7Pnz8gcIyTnDYSq3+pcAF34dWq/iNj+V/8y9Vw== taher@Mac.tbz.local
groups:
  - microk8s
system_info:
  default_user:
    groups: [microk8s]
ssh_pwauth: false
disable_root: false
package_update: true
package_upgrade: true
packages:
  - curl
runcmd:
  - sudo snap install microk8s --classic
  - mkdir /home/ubuntu/.kube
EOF

  # Knoten-Definitionen (Name -> IP)
  nodes = {
    master = var.master_ip
    node1  = var.node1_ip
    node2  = var.node2_ip
  }
}

########################
# Network Interfaces (ENIs)
########################

resource "aws_network_interface" "nodes" {
  for_each        = local.nodes
  subnet_id       = aws_subnet.main.id
  private_ips     = [each.value]
  security_groups = [aws_security_group.k8s.id]

  tags = {
    Name = "eni-${each.key}"
  }
}

########################
# Elastic IPs
########################

resource "aws_eip" "nodes" {
  for_each          = aws_network_interface.nodes
  domain            = "vpc"
  network_interface = each.value.id

  depends_on = [aws_internet_gateway.igw]

  tags = {
    Name = "eip-${each.key}"
  }
}

########################
# EC2 Instanzen
########################

resource "aws_instance" "nodes" {
  for_each = aws_network_interface.nodes

  ami           = var.ami_id
  instance_type = var.instance_type

  network_interface {
    network_interface_id = each.value.id
    device_index         = 0
  }

  user_data = local.cloud_init

  tags = {
    Name = "k8s-${each.key}"
  }
}

