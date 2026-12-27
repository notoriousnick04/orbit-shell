#!/usr/bin/env bash
echo "Orbit: toggle passwordless sudo"
echo
if sudo -n -l 2>/dev/null | grep -q NOPASSWD; then
  echo "Currently: ON (disabling...)"
  echo
  if sudo rm -f "/etc/sudoers.d/99-nopasswd-$USER"; then
    echo "Done. Passwordless sudo disabled."
  else
    echo "Failed."
  fi
else
  echo "Currently: OFF (enabling...)"
  echo
  if pkexec sh -c "echo '$USER ALL=(ALL) NOPASSWD: ALL' > '/etc/sudoers.d/99-nopasswd-$USER' && chmod 440 '/etc/sudoers.d/99-nopasswd-$USER'"; then
    echo "Done. Passwordless sudo enabled."
  else
    echo "Failed or cancelled."
  fi
fi
sleep 1
