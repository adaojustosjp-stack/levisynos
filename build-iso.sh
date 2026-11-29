#!/bin/bash
# Gera a ISO do LevisynOS (Debian 13 "trixie"). Execute como root em um Debian 13.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")" && pwd)"
WORK="${WORK_DIR:-/var/tmp/levisyn-work}"
OUT="${OUT_DIR:-$ROOT/out}"

[ "$EUID" -eq 0 ] || { echo "Execute com sudo." >&2; exit 1; }
command -v lb >/dev/null || { echo "Instale: apt install live-build" >&2; exit 1; }
if findmnt -rn -o TARGET | grep -qF "$WORK/"; then
  echo "Há montagens ativas em $WORK. Reinicie antes de compilar." >&2; exit 1
fi

rm -rf --one-file-system "$WORK"
mkdir -p "$WORK" "$OUT"
cd "$WORK"

lb config noauto \
  --mode debian \
  --distribution trixie \
  --architectures amd64 \
  --binary-images iso-hybrid \
  --archive-areas "main contrib non-free non-free-firmware" \
  --security true \
  --updates true \
  --debian-installer none \
  --apt-recommends true \
  --iso-application "LevisynOS" \
  --iso-volume "LEVISYNOS" \
  --bootappend-live "boot=live components quiet splash locales=pt_BR.UTF-8 keyboard-layouts=br timezone=America/Sao_Paulo"

# pacotes
mkdir -p config/package-lists config/hooks/normal config/includes.chroot
cp "$ROOT/config/packages.levisyn" config/package-lists/levisyn.list.chroot

# arquivos do sistema (o instalador copia tudo para o disco)
I=config/includes.chroot
cp -r "$ROOT/config/system/." "$I/"
install -Dm755 "$ROOT/scripts/levisyn-weekly-update.sh" "$I/usr/local/bin/levisyn-weekly-update"
chmod 755 "$I"/usr/local/bin/*

cat > config/hooks/normal/9000-levisyn.hook.chroot <<'HOOK'
#!/bin/sh
set -e
sed -i 's/^# *pt_BR.UTF-8/pt_BR.UTF-8/' /etc/locale.gen
locale-gen
glib-compile-schemas /usr/share/glib-2.0/schemas
plymouth-set-default-theme levisyn
update-initramfs -u
systemctl enable NetworkManager.service lightdm.service earlyoom.service \
  bluetooth.service levisyn-flathub.service levisyn-weekly-update.timer fstrim.timer
HOOK
chmod 755 config/hooks/normal/9000-levisyn.hook.chroot

lb build

mv -f ./*.hybrid.iso "$OUT/LevisynOS-x86_64.iso"
(cd "$OUT" && sha256sum LevisynOS-x86_64.iso > SHA256SUMS)
echo "ISO pronta em $OUT/LevisynOS-x86_64.iso"

# --- LevisynOS Visual (DDE 25 + HarmonyOS + macOS) & Apps ---
mkdir -p config/includes.chroot/usr/local/share/applications config/includes.chroot/etc/xdg/xfce4/xfconf/xfce-perchannel-xml config/includes.chroot/etc/xdg/gtk-3.0
for f in /usr/share/applications/thunar.desktop /usr/share/applications/org.gnome.Software.desktop /usr/share/applications/xfce4-terminal.desktop /usr/share/applications/xfce4-settings-manager.desktop; do
  [ -f "$f" ] && cp "$f" config/includes.chroot/usr/local/share/applications/
done
sed -i 's/^Name=.*/Name=Arquivos LevisynOS/' config/includes.chroot/usr/local/share/applications/thunar.desktop 2>/dev/null || true
sed -i 's/^Name=.*/Name=LevisynOS Store/' config/includes.chroot/usr/local/share/applications/org.gnome.Software.desktop 2>/dev/null || true
sed -i 's/^Name=.*/Name=Terminal LevisynOS/' config/includes.chroot/usr/local/share/applications/xfce4-terminal.desktop 2>/dev/null || true
sed -i 's/^Name=.*/Name=Ajustes LevisynOS/' config/includes.chroot/usr/local/share/applications/xfce4-settings-manager.desktop 2>/dev/null || true
cat <<'CSS' > config/includes.chroot/etc/xdg/gtk-3.0/gtk.css
button, .button { border-radius: 999px; transition: all 160ms ease; }
window, .background, entry, notebook > header > tab { border-radius: 14px; }
CSS
cat <<'XFW' > config/includes.chroot/etc/xdg/xfce4/xfconf/xfce-perchannel-xml/xfwm4.xml
<?xml version="1.0" encoding="UTF-8"?>
<channel name="xfwm4" version="1.0">
  <property name="general" type="empty">
    <property name="theme" type="string" value="Default"/>
    <property name="title_alignment" type="string" value="center"/>
    <property name="button_layout" type="string" value="CMH|O"/>
    <property name="use_compositing" type="bool" value="true"/>
    <property name="zoom_desktop" type="bool" value="true"/>
  </property>
</channel>
XFW
cat <<'PNL' > config/includes.chroot/etc/xdg/xfce4/xfconf/xfce-perchannel-xml/xfce4-panel.xml
<?xml version="1.0" encoding="UTF-8"?>
<channel name="xfce4-panel" version="1.0">
  <property name="configver" type="int" value="2"/>
  <property name="panels" type="array">
    <value type="int" value="1"/>
    <property name="panel-1" type="empty">
      <property name="position" type="string" value="p=12;x=0;y=0"/>
      <property name="length" type="uint" value="65"/>
      <property name="size" type="uint" value="48"/>
      <property name="background-style" type="uint" value="1"/>
      <property name="background-rgba" type="array">
        <value type="double" value="0.10"/>
        <value type="double" value="0.12"/>
        <value type="double" value="0.16"/>
        <value type="double" value="0.82"/>
      </property>
    </property>
  </property>
</channel>
PNL
