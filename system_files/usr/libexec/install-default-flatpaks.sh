#!/usr/bin/env bash
set -euo pipefail

# S'assure que le dépôt Flathub est bien configuré au niveau système
flatpak remote-add --if-not-exists --system flathub https://flathub.org

# Installe chaque Flatpak listé (ignore les commentaires et lignes vides)
grep -Ev '^\s*($|#)' /etc/flatpak/default-flatpaks.txt | xargs -r flatpak install -y --noninteractive --system flathub
