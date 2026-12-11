resource "aws_dynamodb_table" "cart_items" {
  name         = var.cart_table_name
  billing_mode = "PAY_PER_REQUEST"
  hash_key     = "id"

  attribute {
    name = "id"
    type = "S"
  }

  attribute {
    name = "customerId"
    type = "S"
  }

  global_secondary_index {
    name = "idx_global_customerId"

    key_schema {
      attribute_name = "customerId"
      key_type       = "HASH"
    }

    projection_type = "ALL"
  }

  point_in_time_recovery {
    enabled = false
  }

  tags = merge(local.common_tags, {
    Name    = var.cart_table_name
    Service = "cart"
  })
}
