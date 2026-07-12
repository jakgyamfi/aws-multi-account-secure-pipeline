output "bucket_name" {
  value = aws_s3_bucket.this.bucket
}

output "bucket_arn" {
  value = aws_s3_bucket.this.arn
}

output "kms_key_arn" {
  description = "CMK ARN -- consuming compute needs kms:Decrypt + kms:GenerateDataKey on it."
  value       = aws_kms_key.this.arn
}
