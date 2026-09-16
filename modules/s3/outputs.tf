output "bucket_name" {
  value = aws_s3_bucket.ml_artifacts.id
}

output "bucket_arn" {
  value = aws_s3_bucket.ml_artifacts.arn
}
