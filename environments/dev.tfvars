environment   = "dev"
aws_region    = "eu-west-1"
instance_type = "t3.medium"
key_name      = "ml-stack-dev"
# restrict to your own IP/32 before applying
allowed_cidr        = "0.0.0.0/0"
root_volume_size_gb = 30
