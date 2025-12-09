variable "aws_region" {
  description = "AWS region"
  type        = string
  default     = "us-east-1"
}

variable "vpc_cidr" {
  description = "CIDR block for VPC"
  type        = string
  default     = "172.31.0.0/16"
}

variable "subnet_cidr" {
  description = "CIDR block for subnet (must include all node IPs)"
  type        = string
  default     = "172.31.64.0/20"
}

variable "ami_id" {
  description = "Ubuntu AMI ID (HVM, x86_64)"
  type        = string
  default     = "ami-0ecb62995f68bb549"
}

variable "instance_type" {
  description = "EC2 instance type"
  type        = string
  default     = "t2.medium"
}

variable "master_ip" {
  description = "Private IP for master"
  type        = string
  default     = "172.31.64.100"
}

variable "node1_ip" {
  description = "Private IP for node1"
  type        = string
  default     = "172.31.64.110"
}

variable "node2_ip" {
  description = "Private IP for node2"
  type        = string
  default     = "172.31.64.120"
}

