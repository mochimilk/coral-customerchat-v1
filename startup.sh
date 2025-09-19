#!/bin/sh
# Add script tag to index.html
if [ -f /usr/share/nginx/html/index.html ]; then
    sed -i 's/<head>/<head><script src="\/api-init.js"><\/script>/' /usr/share/nginx/html/index.html
else
    echo "Warning: /usr/share/nginx/html/index.html not found. Skipping script injection."
fi
# Start Nginx
nginx -g 'daemon off;'
