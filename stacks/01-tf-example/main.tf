resource "random_pet" "bucket_name" {
  prefix = "tf"
  length = 3
}

resource "aws_s3_bucket" "example" {
  bucket        = random_pet.bucket_name.id
  force_destroy = true
}
