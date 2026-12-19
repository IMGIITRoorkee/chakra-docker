"""Compose healthcheck for chakra-backend: exits 0 when gunicorn answers /health/ with 200."""

import os
import sys
import urllib.request

# Django rejects a Host outside ALLOWED_HOSTS, so ask as the first allowed host.
host = os.environ.get('ALLOWED_HOSTS', '').split(',')[0].strip().lstrip('.')
if host in ('', '*'):
    host = 'localhost'

request = urllib.request.Request('http://127.0.0.1:8000/health/', headers={'Host': host})
try:
    with urllib.request.urlopen(request, timeout=5) as response:
        sys.exit(0 if response.status == 200 else 1)
except Exception as error:
    print(f'chakra-backend unhealthy: {error}', file=sys.stderr)
    sys.exit(1)
