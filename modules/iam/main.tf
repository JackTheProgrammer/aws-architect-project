
# Create IAM roles.
resource "aws_iam_role" "this" {
  for_each = var.roles

  name               = each.key
  description        = each.value.description
  assume_role_policy = each.value.trust_policy
  tags               = each.value.tags
}

# Create Rahbar IAM users.
# No permissions are attached directly to these users.
resource "aws_iam_user" "this" {
  for_each = var.users

  name = each.key
  path = "/"

  tags = merge(each.value.tags, {
    Role = each.value.role_name
  })
}

# Create customer-managed IAM policies.
resource "aws_iam_policy" "this" {
  for_each = var.policies

  name        = "${var.name_prefix}-${each.key}"
  description = each.value.description
  policy      = each.value.policy_json
}

# Build role-to-policy attachment mappings.
locals {
  role_policy_attachments = flatten([
    for policy_key, policy in var.policies : [
      for role_name in policy.role_names : {
        key        = "${policy_key}-${role_name}"
        policy_key = policy_key
        role_name  = role_name
      }
    ]
  ])
}

# Attach customer-managed policies to roles.
resource "aws_iam_role_policy_attachment" "custom" {
  for_each = {
    for attachment in local.role_policy_attachments :
    attachment.key => attachment
  }

  role       = aws_iam_role.this[each.value.role_name].name
  policy_arn = aws_iam_policy.this[each.value.policy_key].arn
}

# Attach AWS-managed policies to roles.
resource "aws_iam_role_policy_attachment" "managed" {
  for_each = var.managed_policy_attachments

  role       = aws_iam_role.this[each.value.role_name].name
  policy_arn = each.value.policy_arn
}