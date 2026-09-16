output "instance_id" {
  value = aws_instance.ml_stack.id
}

output "public_ip" {
  value = aws_instance.ml_stack.public_ip
}
