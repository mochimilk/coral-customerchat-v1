# #!/usr/bin/env pwsh

# # Set environment variable to skip packaging
# $env:AZURE_SKIP_PACKAGE = "true"

# # Run azd up, skipping the package step
# Write-Host "Running azd up with packaging skipped..."
# azd up

# # Reset environment variable
# $env:AZURE_SKIP_PACKAGE = "" 