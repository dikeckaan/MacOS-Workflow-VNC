#!/usr/bin/env bash
set -Eeuo pipefail

: "${VNC_USER_PASSWORD:?Missing GitHub Actions secret VNC_USER_PASSWORD}"
: "${VNC_PASSWORD:?Missing GitHub Actions secret VNC_PASSWORD}"

if [ "${#VNC_PASSWORD}" -lt 8 ]; then
  echo "VNC_PASSWORD must contain at least 8 characters (macOS legacy VNC uses the first 8)." >&2
  exit 1
fi

# Create a dedicated desktop account if it does not already exist.
if ! sudo dscl . -read /Users/vncuser >/dev/null 2>&1; then
  sudo dscl . -create /Users/vncuser
  sudo dscl . -create /Users/vncuser UserShell /bin/bash
  sudo dscl . -create /Users/vncuser RealName "VNC User"
  sudo dscl . -create /Users/vncuser UniqueID 1001
  sudo dscl . -create /Users/vncuser PrimaryGroupID 80
  sudo dscl . -create /Users/vncuser NFSHomeDirectory /Users/vncuser
fi

sudo dscl . -passwd /Users/vncuser "$VNC_USER_PASSWORD"
sudo createhomedir -c -u vncuser >/dev/null

# Enable macOS's built-in Screen Sharing/VNC service.
KICKSTART="/System/Library/CoreServices/RemoteManagement/ARDAgent.app/Contents/Resources/kickstart"
sudo "$KICKSTART" -configure -allowAccessFor -allUsers -privs -all
sudo "$KICKSTART" -configure -clientopts -setvnclegacy -vnclegacy yes

# macOS legacy VNC authentication uses only the first 8 characters.
VNC_HASH="$(printf '%s\n' "${VNC_PASSWORD:0:8}" | perl -we 'BEGIN { @k = unpack "C*", pack "H*", "1734516E8BA8C5E2FF1C39567390ADCA" }; $_ = <>; chomp; @p = unpack "C*", $_; foreach (@k) { printf "%02X", $_ ^ (shift @p || 0) }; print "\n"')"
printf '%s\n' "$VNC_HASH" | sudo tee /Library/Preferences/com.apple.VNCSettings.txt >/dev/null
sudo chmod 600 /Library/Preferences/com.apple.VNCSettings.txt

sudo "$KICKSTART" -restart -agent -console
sudo "$KICKSTART" -activate
