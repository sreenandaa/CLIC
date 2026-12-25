#!/bin/bash

# Clone Flutter if it doesn't exist
if [ ! -d "flutter" ]; then
  git clone https://github.com -b stable
fi

# Enable web and build
./flutter/bin/flutter config --enable-web
./flutter/bin/flutter build web --release