output "vpc_id" {
  value = aws_vpc.main.id
}

output "subnet_id" {
  value = aws_subnet.main.id
}

output "private_ips" {
  value = {
    for name, inst in aws_instance.nodes :
    name => inst.private_ip
  }
}

output "public_ips" {
  value = {
    for name, eip in aws_eip.nodes :
    name => eip.public_ip
  }
}

