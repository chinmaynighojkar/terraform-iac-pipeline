environment   = "staging"
aws_region    = "eu-west-1"
instance_type = "t3.large"
key_name      = "ml-stack-staging"
# restrict to your own IP/32 before applying
allowed_cidr        = "0.0.0.0/0"
root_volume_size_gb = 50
