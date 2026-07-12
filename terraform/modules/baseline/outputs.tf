output "tags" {
  value = local.common_tags
}

# Re-export project so other modules read the constant from one source of truth
# instead of each account re-declaring it.
output "project" {
  value = var.project
}
