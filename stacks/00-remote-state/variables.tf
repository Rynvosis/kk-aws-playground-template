variable "playground_account_id" {
    type = string
}

variable "region" {
    type = string

    validation {
        condition     = contains(["us-east-1", "us-west-2", "us-east-2"], var.region)
        error_message = "Region must be one of: us-east-1, us-west-2, us-east-2."
    }
}