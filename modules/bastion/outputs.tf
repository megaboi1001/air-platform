output "bastion_public_ip" {
  value       = length(aws_instance.ec2_instance) > 0 ? aws_instance.ec2_instance[0].public_ip : null
  description = "The public IP address of the bastion host"
}
