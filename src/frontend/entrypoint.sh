#!/bin/sh

# Path to the main HTML file served by Nginx
TARGET_HTML_FILE="/usr/share/nginx/html/index.html"

# Check if the HTML file exists
if [ -f "$TARGET_HTML_FILE" ]; then
  # Check if the APP_API_BASE_URL environment variable is set and not empty
  if [ -n "$APP_API_BASE_URL" ]; then
    echo "INFO: APP_API_BASE_URL is set to '$APP_API_BASE_URL'. Injecting into $TARGET_HTML_FILE."
    
    # Escape special characters in the URL for safe use in a JavaScript string:
    # 1. Backslashes become \\
    # 2. Single quotes become \'
    ESCAPED_URL=$(echo "$APP_API_BASE_URL" | sed -e 's/\\/\\\\/g' -e "s/'/\\\'/g")
    
    # Construct the script tag to be injected.
    # This script will define window.APP_API_BASE_URL on the client side.
    # Indentation is for readability in the final HTML.
    INJECT_SCRIPT_TAG="    <script>\n      window.APP_API_BASE_URL = '$ESCAPED_URL';\n    </script>"
    
    # Use sed to insert the script tag just before the closing </head> tag in index.html.
    # The -i flag edits the file in-place.
    # The construct '/<\/head>/i\' tells sed to insert text before the line matching </head>.
    # The text to insert follows on the subsequent lines.
    sed -i -e "/<\/head>/i\\
$INJECT_SCRIPT_TAG
" "$TARGET_HTML_FILE"
    
    echo "INFO: Injection of APP_API_BASE_URL into $TARGET_HTML_FILE complete."
  else
    echo "INFO: APP_API_BASE_URL environment variable is not set or is empty. Skipping injection."
    # In this case, your chatService.ts will fall back to using '/api'.
  fi
else
  echo "WARNING: $TARGET_HTML_FILE not found. Cannot inject APP_API_BASE_URL."
fi

# Start Nginx in the foreground
echo "Starting Nginx..."
exec nginx -g "daemon off;" 