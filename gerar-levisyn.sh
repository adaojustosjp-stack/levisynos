#!/usr/bin/env bash
set -euo pipefail

echo "=========================================="
echo "  AUTOMACAO COMPLETA - LEVISYN OS & STORE"
echo "=========================================="

# 1. Localizar automaticamente a pasta raiz do sistema base (chroot / squashfs-root)
ROOTFS=""
CANDIDATES=(
  "${1:-}"
  "squashfs-root"
  "rootfs"
  "chroot"
  "edit"
  "work/rootfs"
  "work/chroot"
  "/mnt/rootfs"
  "/mnt/chroot"
)

for dir in "${CANDIDATES[@]}"; do
  if [ -n "$dir" ] && [ -d "$dir/usr/share/applications" ]; then
    ROOTFS="$dir"
    break
  fi
done

if [ -z "$ROOTFS" ]; then
  FOUND_APP_DIR="$(find . -maxdepth 4 -type d -path "*/usr/share/applications" 2>/dev/null | head -n 1 || true)"
  if [ -n "$FOUND_APP_DIR" ]; then
    ROOTFS="${FOUND_APP_DIR%/usr/share/applications}"
  fi
fi

if [ -z "$ROOTFS" ]; then
  echo "Aviso: pasta raiz do sistema ainda nao encontrada; criando em ./rootfs para deixar tudo preparado."
  ROOTFS="./rootfs"
fi

echo "[1/6] Pasta alvo detectada: $ROOTFS"

# 2. Criar pastas essenciais no sistema base
echo "[2/6] Criando estrutura de pastas do Levisyn OS e Levisyn Store..."
mkdir -p "$ROOTFS/usr/share/applications"
mkdir -p "$ROOTFS/usr/share/icons/hicolor/scalable/apps"
mkdir -p "$ROOTFS/usr/share/themes/LevisynOS-Hybrid/gtk-3.0"
mkdir -p "$ROOTFS/usr/local/share/levisyn-previews"
mkdir -p "$ROOTFS/usr/local/share/levisyn-installer"
mkdir -p "$ROOTFS/usr/local/bin"

# 3. Aplicar estilo visual hibrido leve (HarmonyOS + macOS + DDE 25)
echo "[3/6] Aplicando tema visual hibrido leve..."
cat << 'EOF' > "$ROOTFS/usr/share/themes/LevisynOS-Hybrid/gtk-3.0/gtk.css"
window, dialog, .background {
  background-color: #f4f6f9;
  color: #181c22;
}

button, .button, entry {
  border-radius: 12px;
  box-shadow: none;
}

.card, list row, box.card {
  border-radius: 16px;
  box-shadow: none;
}

headerbar, .titlebar {
  border-radius: 14px 14px 0 0;
  box-shadow: none;
}
EOF

# 4. Criar atalho oficial da Levisyn Store e atalhos com identidade Levisyn OS
echo "[4/6] Configurando Levisyn Store e atalhos do Levisyn OS..."
cat << 'EOF' > "$ROOTFS/usr/share/applications/levisyn-store.desktop"
[Desktop Entry]
Version=1.0
Type=Application
Name=Levisyn Store
GenericName=Loja de Aplicativos Levisyn OS
Comment=Instale e gerencie aplicativos no Levisyn OS com visual hibrido leve
Exec=env GTK_THEME=LevisynOS-Hybrid gnome-software
Icon=levisyn-store
Terminal=false
Categories=System;PackageManager;
Keywords=store;loja;apps;aplicativos;levisyn;levisyn-os;
EOF

# 5. Copiar tudo que existir nas pastas do projeto automaticamente
echo "[5/6] Copiando pastas do projeto (temas, icones, previas, instalador e sistema-alvo)..."
if [ -d "sistema-alvo" ]; then
  cp -rf sistema-alvo/* "$ROOTFS/" 2>/dev/null || true
fi

if [ -d "temas-e-icones/temas" ]; then
  cp -rf temas-e-icones/temas/* "$ROOTFS/usr/share/themes/" 2>/dev/null || true
elif [ -d "temas-e-icones" ]; then
  cp -rf temas-e-icones/* "$ROOTFS/usr/share/themes/" 2>/dev/null || true
fi

if [ -d "temas-e-icones/icones" ]; then
  cp -rf temas-e-icones/icones/* "$ROOTFS/usr/share/icons/" 2>/dev/null || true
fi

if [ -d "aplicativos-e-previas/desktop" ]; then
  cp -rf aplicativos-e-previas/desktop/* "$ROOTFS/usr/share/applications/" 2>/dev/null || true
fi

if [ -d "aplicativos-e-previas/previas" ]; then
  cp -rf aplicativos-e-previas/previas/* "$ROOTFS/usr/local/share/levisyn-previews/" 2>/dev/null || true
fi

if [ -d "instalador-levisy" ]; then
  cp -rf instalador-levisy/* "$ROOTFS/usr/local/share/levisyn-installer/" 2>/dev/null || true
  find "$ROOTFS/usr/local/share/levisyn-installer" -type f -name "*.sh" -exec chmod +x {} + 2>/dev/null || true
fi

# Atualizar caches dentro do chroot se disponivel
if command -v chroot >/dev/null 2>&1 && [ -d "$ROOTFS/usr/bin" ]; then
  chroot "$ROOTFS" update-desktop-database /usr/share/applications 2>/dev/null || true
  chroot "$ROOTFS" gtk-update-icon-cache -f -t /usr/share/icons/* 2>/dev/null || true
fi

# 6. Integrar automaticamente no build-iso.sh se ele existir na pasta
echo "[6/6] Integrando automaticamente ao build-iso.sh (se presente)..."
if [ -f "build-iso.sh" ]; then
  if ! grep -q "gerar-levisyn.sh" "build-iso.sh"; then
    cp -f "build-iso.sh" "build-iso.sh.bak"
    tmp_script="$(mktemp)"
    awk '
      /xorriso|mksquashfs|genisoimage/ && !done {
        print "# Aplicacao automatica do Levisyn OS e Levisyn Store antes de gerar a ISO"
        print "bash ./gerar-levisyn.sh"
        done=1
      }
      { print }
    ' "build-iso.sh" > "$tmp_script"

    if grep -q "gerar-levisyn.sh" "$tmp_script"; then
      mv "$tmp_script" "build-iso.sh"
      chmod +x "build-iso.sh"
      echo "build-iso.sh atualizado automaticamente (backup salvo em build-iso.sh.bak)."
    else
      rm -f "$tmp_script"
      {
        echo ""
        echo "# Aplicacao automatica do Levisyn OS e Levisyn Store"
        echo "bash ./gerar-levisyn.sh"
      } >> "build-iso.sh"
      echo "Bloco automatico adicionado ao final do build-iso.sh."
    fi
  else
    echo "build-iso.sh ja possui a chamada automatica."
  fi
fi

echo "=========================================="
echo "  CONCLUIDO COM SUCESSO! Alvo: $ROOTFS"
echo "=========================================="
