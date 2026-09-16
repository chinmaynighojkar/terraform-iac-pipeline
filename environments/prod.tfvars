environment   = "prod"
aws_region    = "eu-west-1"
instance_type = "m5.xlarge"
key_name      = "ml-stack-prod"
# restrict to your office/VPN CIDR before applying, never 0.0.0.0/0 in prod
allowed_cidr        = "0.0.0.0/0"
root_volume_size_gb = 100
