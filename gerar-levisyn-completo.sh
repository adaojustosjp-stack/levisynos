#!/usr/bin/env bash
set -euo pipefail

ZIP_BASE="LevisynOS-v2.zip"
TMP_DIR="./tmp-levisyn-build"
SAIDA_DIR="./ISO-PRONTA"
ISO_FINAL="$SAIDA_DIR/LevisynOS-Harmony-Mac-DDE25.iso"

if [ ! -f "$ZIP_BASE" ]; then
  echo "Erro: arquivo $ZIP_BASE nao encontrado na raiz do repositorio."
  exit 1
fi

echo "[1/6] Limpando temporarios antigos e extraindo $ZIP_BASE..."
rm -rf "$TMP_DIR" "$SAIDA_DIR"
mkdir -p "$TMP_DIR/base" "$SAIDA_DIR"
unzip -q "$ZIP_BASE" -d "$TMP_DIR/base"

SUBDIR_UNICA="$(find "$TMP_DIR/base" -mindepth 1 -maxdepth 1 -type d)"
COUNT_DIRS="$(printf '%s\n' "$SUBDIR_UNICA" | sed '/^$/d' | wc -l)"
if [ "$COUNT_DIRS" -eq 1 ] && [ -z "$(find "$TMP_DIR/base" -mindepth 1 -maxdepth 1 ! -type d)" ]; then
  ROOTFS="$SUBDIR_UNICA"
else
  ROOTFS="$TMP_DIR/base"
fi

echo "[2/6] Criando estrutura de tema (macOS + DDE 25 + HarmonyOS), boot, som, apps e instalador..."
mkdir -p \
  "$ROOTFS/usr/share/themes/LevisynOS-Mac-DDE25-Harmony/gtk-3.0" \
  "$ROOTFS/usr/share/applications" \
  "$ROOTFS/usr/local/bin" \
  "$ROOTFS/usr/local/share/levisyn-installer" \
  "$ROOTFS/usr/share/sounds/levisyn" \
  "$ROOTFS/usr/share/plymouth/themes/levisyn-boot" \
  "$ROOTFS/etc/xdg/autostart" \
  "$ROOTFS/etc/skel/Desktop"

# Tema visual baseado na previa (cantos arredondados, fundos claros, controles suaves)
cat << 'EOF' > "$ROOTFS/usr/share/themes/LevisynOS-Mac-DDE25-Harmony/gtk-3.0/gtk.css"
window, dialog, .background {
  background-color: #eef2f7;
  color: #151922;
}

headerbar, .titlebar {
  background-color: #ffffff;
  color: #151922;
  border-radius: 16px 16px 0 0;
  box-shadow: none;
}

button, .button, entry {
  border-radius: 12px;
  box-shadow: none;
}

button.suggested-action {
  background-color: #3b5bdb;
  color: #ffffff;
}

.card, list row, box.card, frame {
  background-color: #ffffff;
  border-radius: 18px;
  box-shadow: none;
}
EOF

# Loja LevisynOS (reformulada a partir da loja do GNOME com visual hibrido)
cat << 'EOF' > "$ROOTFS/usr/local/bin/levisyn-store"
#!/usr/bin/env bash
export GTK_THEME="LevisynOS-Mac-DDE25-Harmony"
export XDG_CURRENT_DESKTOP="DDE:GNOME"
exec gnome-software "$@"
EOF
chmod +x "$ROOTFS/usr/local/bin/levisyn-store"

cat << 'EOF' > "$ROOTFS/usr/share/applications/levisyn-store.desktop"
[Desktop Entry]
Version=1.0
Type=Application
Name=Loja LevisynOS
GenericName=Loja de Aplicativos LevisynOS
Comment=Loja reformulada do GNOME com estilo macOS, DDE 25 e HarmonyOS
Exec=/usr/local/bin/levisyn-store
Icon=system-software-install
Terminal=false
Categories=System;PackageManager;
Keywords=loja;store;gnome-software;levisynos;aplicativos;
EOF

# Wrappers e atalhos dos aplicativos com o nome LevisynOS (reaproveitando apps existentes)
criar_app_levisyn() {
  local slug="$1"
  local nome_app="$2"
  local comentario="$3"
  local icone="$4"
  local categorias="$5"
  shift 5
  local comandos=("$@")

  local bin_path="$ROOTFS/usr/local/bin/levisyn-${slug}"
  {
    echo "#!/usr/bin/env bash"
    echo "export GTK_THEME=\"LevisynOS-Mac-DDE25-Harmony\""
    for cmd in "${comandos[@]}"; do
      local exe_nome
      exe_nome="$(echo "$cmd" | awk '{print $1}')"
      echo "if command -v $exe_nome >/dev/null 2>&1; then exec $cmd \"\$@\"; fi"
    done
    echo "echo \"$nome_app nao encontrou aplicativo base instalado no sistema.\""
    echo "exit 1"
  } > "$bin_path"
  chmod +x "$bin_path"

  cat << EOF > "$ROOTFS/usr/share/applications/levisyn-${slug}.desktop"
[Desktop Entry]
Version=1.0
Type=Application
Name=${nome_app}
Comment=${comentario}
Exec=/usr/local/bin/levisyn-${slug}
Icon=${icone}
Terminal=false
Categories=${categorias}
EOF
}

criar_app_levisyn "calendario" "Calendário LevisynOS" "Calendário com visual LevisynOS" "x-office-calendar" "Office;Calendar;" "gnome-calendar" "calcurse" "xdg-open https://calendar.google.com"
criar_app_levisyn "calculadora" "Calculadora LevisynOS" "Calculadora com visual LevisynOS" "accessories-calculator" "Utility;Calculator;" "gnome-calculator" "xcalc" "bc"
criar_app_levisyn "musica" "Música LevisynOS" "Player de música com visual LevisynOS" "multimedia-player" "AudioVideo;Audio;Player;" "rhythmbox" "lolita" "mpv --player-operation-mode=pseudo-gui"
criar_app_levisyn "video" "Vídeo LevisynOS" "Reprodutor de vídeo com visual LevisynOS" "video-x-generic" "AudioVideo;Video;Player;" "totem" "mpv" "vlc"
criar_app_levisyn "foto" "Foto LevisynOS" "Visualizador de fotos com visual LevisynOS" "image-x-generic" "Graphics;Viewer;" "eog" "loupe" "gthumb"

# Terminal LevisynOS (janela escura estilo previa + nome LevisynOS)
cat << 'EOF' > "$ROOTFS/usr/local/bin/levisyn-terminal"
#!/usr/bin/env bash
export GTK_THEME="LevisynOS-Mac-DDE25-Harmony"
if command -v deepin-terminal >/dev/null 2>&1; then
  exec deepin-terminal "$@"
elif command -v gnome-terminal >/dev/null 2>&1; then
  exec gnome-terminal --title="Terminal LevisynOS" "$@"
elif command -v xfce4-terminal >/dev/null 2>&1; then
  exec xfce4-terminal --title="Terminal LevisynOS" "$@"
else
  exec xterm -T "Terminal LevisynOS" -bg "#12161f" -fg "#f3f5f9" "$@"
fi
EOF
chmod +x "$ROOTFS/usr/local/bin/levisyn-terminal"

cat << 'EOF' > "$ROOTFS/usr/share/applications/levisyn-terminal.desktop"
[Desktop Entry]
Version=1.0
Type=Application
Name=Terminal LevisynOS
Comment=Terminal do sistema LevisynOS
Exec=/usr/local/bin/levisyn-terminal
Icon=utilities-terminal
Terminal=false
Categories=System;TerminalEmulator;
EOF

# Inicializacao (Plymouth) com nome LevisynOS e estilo HarmonyOS
cat << 'EOF' > "$ROOTFS/usr/share/plymouth/themes/levisyn-boot/levisyn-boot.plymouth"
[Plymouth Theme]
Name=LevisynOS Boot
Description=Inicializacao LevisynOS (HarmonyOS + DDE 25 + macOS)
ModuleName=script

[script]
ImageDir=/usr/share/plymouth/themes/levisyn-boot
ScriptFile=/usr/share/plymouth/themes/levisyn-boot/levisyn-boot.script
EOF

cat << 'EOF' > "$ROOTFS/usr/share/plymouth/themes/levisyn-boot/levisyn-boot.script"
Window.SetBackgroundTopColor(0.05, 0.08, 0.16);
Window.SetBackgroundBottomColor(0.11, 0.17, 0.30);

logo_img = Image.Text("LevisynOS", 1.0, 1.0, 1.0, 1.0, "Sans Bold 36");
tag_img = Image.Text("macOS • DDE 25 • HarmonyOS", 0.72, 0.84, 1.0, 1.0, "Sans 13");

logo_sprite = Sprite(logo_img);
logo_sprite.SetX(Window.GetWidth() / 2 - logo_img.GetWidth() / 2);
logo_sprite.SetY(Window.GetHeight() / 2 - 30);

tag_sprite = Sprite(tag_img);
tag_sprite.SetX(Window.GetWidth() / 2 - tag_img.GetWidth() / 2);
tag_sprite.SetY(Window.GetHeight() / 2 + 24);
EOF

# Som de inicializacao ao entrar na sessao
cat << 'EOF' > "$ROOTFS/usr/local/bin/levisyn-startup-sound.sh"
#!/usr/bin/env bash
for som in \
  "/usr/share/sounds/levisyn/startup.ogg" \
  "/usr/share/sounds/levisyn/startup.wav" \
  "/usr/share/sounds/freedesktop/stereo/service-login.oga"
do
  if [ -f "$som" ]; then
    if command -v paplay >/dev/null 2>&1; then
      paplay "$som" 2>/dev/null && exit 0
    fi
    if command -v aplay >/dev/null 2>&1; then
      aplay "$som" 2>/dev/null && exit 0
    fi
  fi
done
exit 0
EOF
chmod +x "$ROOTFS/usr/local/bin/levisyn-startup-sound.sh"

cat << 'EOF' > "$ROOTFS/etc/xdg/autostart/levisyn-startup-sound.desktop"
[Desktop Entry]
Type=Application
Name=LevisynOS Som de Inicializacao
Exec=/usr/local/bin/levisyn-startup-sound.sh
Hidden=false
NoDisplay=true
X-GNOME-Autostart-enabled=true
EOF

# Instalador novo do LevisynOS
cat << 'EOF' > "$ROOTFS/usr/local/bin/levisyn-installer"
#!/usr/bin/env bash
export GTK_THEME="LevisynOS-Mac-DDE25-Harmony"
if command -v calamares >/dev/null 2>&1; then
  exec calamares
elif command -v zenity >/dev/null 2>&1; then
  zenity --info \
    --title="Instalador LevisynOS" \
    --text="Bem-vindo ao instalador do LevisynOS (macOS + DDE 25 + HarmonyOS).\n\nVerifique suas particoes e siga os passos da instalacao."
else
  echo "Instalador LevisynOS pronto."
fi
EOF
chmod +x "$ROOTFS/usr/local/bin/levisyn-installer"

cat << 'EOF' > "$ROOTFS/usr/share/applications/levisyn-installer.desktop"
[Desktop Entry]
Version=1.0
Type=Application
Name=Instalar LevisynOS
Comment=Instalador novo do sistema LevisynOS
Exec=/usr/local/bin/levisyn-installer
Icon=system-software-install
Terminal=false
Categories=System;
EOF

cat << 'EOF' > "$ROOTFS/etc/skel/Desktop/Instalar LevisynOS.desktop"
[Desktop Entry]
Version=1.0
Type=Application
Name=Instalar LevisynOS
Comment=Instalador novo do sistema LevisynOS
Exec=/usr/local/bin/levisyn-installer
Icon=system-software-install
Terminal=false
Categories=System;
EOF
chmod +x "$ROOTFS/etc/skel/Desktop/Instalar LevisynOS.desktop"

echo "[3/6] Gerando ISO em $ISO_FINAL..."
XORRISO_ARGS=(-as mkisofs -r -V "LEVISYN_OS" -J -l -o "$ISO_FINAL")

if [ -f "$ROOTFS/isolinux/isolinux.bin" ]; then
  XORRISO_ARGS+=(-b isolinux/isolinux.bin -c isolinux/boot.cat -no-emul-boot -boot-load-size 4 -boot-info-table)
elif [ -f "$ROOTFS/boot/grub/bios.img" ]; then
  XORRISO_ARGS+=(-b boot/grub/bios.img -no-emul-boot -boot-load-size 4 -boot-info-table)
fi

if [ -f "$ROOTFS/boot/grub/efi.img" ]; then
  XORRISO_ARGS+=(-eltorito-alt-boot -e boot/grub/efi.img -no-emul-boot)
elif [ -f "$ROOTFS/EFI/efiboot.img" ]; then
  XORRISO_ARGS+=(-eltorito-alt-boot -e EFI/efiboot.img -no-emul-boot)
fi

xorriso "${XORRISO_ARGS[@]}" "$ROOTFS"

echo "[4/6] Removendo pasta temporaria..."
rm -rf "$TMP_DIR"

echo "[5/6] Conferindo arquivo final:"
ls -lh "$ISO_FINAL"

echo "[6/6] Concluido!"
