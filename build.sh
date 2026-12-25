
#!/usr/bin/env bash
set -e

git clone --depth 1 --branch stable https://github.com/flutter/flutter.git /tmp/flutter

export PATH="/tmp/flutter/bin:$PATH"

flutter config --enable-web

cd flutter_frontend

flutter pub get

flutter build web --release --dart-define=API_BASE_URL=https://clic-backend.onrender.com/api/
