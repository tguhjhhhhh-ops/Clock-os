#!/bin/bash
set -ex
sudo apt-get update
sudo apt-get install -y p7zip-full squashfs-tools xorriso imagemagick zip unzip curl python3
mkdir -p work out
cd work
curl -L -o bliss.iso "https://sourceforge.net/projects/blissos-dev/files/Official/bleeding_edge/Bliss-v16.9.7-x86_64-OFFICIAL-gapps-20240820.iso/download"
mkdir -p iso && 7z x -y bliss.iso -oiso >/dev/null
ls -lh iso

# صور الإقلاع: المربعة شعار، والعريضة الاسم
LOGO=""; OWNER=""
for f in ../Meta_AI*.png ../Meta_AI*.jpg ../boot-logo.png ../owner.png; do
  [ -f "$f" ] || continue
  W=$(identify -format "%w" "$f"); H=$(identify -format "%h" "$f")
  if [ "$W" -gt "$H" ]; then OWNER="$f"; else LOGO="$f"; fi
done
echo "LOGO=$LOGO OWNER=$OWNER"

# قائمة الإقلاع: خلفية سودة وبدون Bliss
find iso -name "*.cfg" -exec sed -i 's/Bliss OS/Clock OS/g; s/BlissOS/Clock OS/g; s/Bliss/Clock OS/g' {} +
find iso -name "*.cfg" -exec sed -i 's|\(linux.*\)|\1 quiet loglevel=0|' {} +
for p in $(find iso -iname "*.png" | grep -i -E "grub|theme|background|splash"); do
  convert -size 1920x1080 xc:black "$p" || true
done

# حذف كتابات Bliss من بداية الإقلاع
if [ -f iso/initrd.img ]; then
  mkdir -p initrd && cd initrd
  zcat ../iso/initrd.img | cpio -idmv || true
  grep -rl -i "bliss" . 2>/dev/null | while read f; do
    sed -i '/[Bb]liss/d' "$f" || true
  done
  find . | cpio -o -H newc | gzip > ../iso/initrd.img
  cd ..
fi

# فك النظام
unsquashfs -d sfs iso/system.sfs
mkdir -p sys
sudo mount -o loop sfs/system.img sys
S=sys/system
[ -d "$S" ] || S=sys
ls "$S"

# حذف الواجهات الثانية وAbout Bliss
sudo find "$S" -iname "*taskbar*" -o -iname "*smartdock*" -o -iname "*smart-dock*" -o -iname "*aboutbliss*" -o -iname "*blissify*" | while read f; do
  echo "REMOVE $f"; sudo rm -rf "$f"
done
sudo find "$S/app" "$S/priv-app" -maxdepth 1 -iname "Launcher3*" -exec rm -rf {} + 2>/dev/null || true

# اسم النظام والملكية
for p in $(sudo find "$S" -name "build.prop"); do
  sudo sed -i 's/Bliss OS/Clock OS/g; s/BlissOS/Clock OS/g' "$p" || true
  echo "ro.clockos.owner=Abdulrahman Ibrahim" | sudo tee -a "$p" >/dev/null
  echo "ro.clockos.made=Made in Iraq" | sudo tee -a "$p" >/dev/null
done

# إضافة التطبيقات
addapp() {
  src=$(ls $1 2>/dev/null | head -1)
  if [ -n "$src" ]; then
    echo "ADDAPP $2 $src"
    sudo mkdir -p "$S/app/$2"
    sudo cp "$src" "$S/app/$2/$2.apk"
    sudo chmod 644 "$S/app/$2/$2.apk"
  else
    echo "MISSING $2"
  fi
}
addapp "../F-Droid.apk" FDroid
addapp "../uptodown*.apk" WinTop
addapp "../app-release*.apk" Nova
addapp "../*15*.apk" Moraslti

# برنامج Word البديل
CODE=$(curl -s https://f-droid.org/api/v1/packages/org.documentfoundation.libreoffice | python3 -c "import sys,json;print(json.load(sys.stdin)['suggestedVersionCode'])" || true)
if [ -n "$CODE" ]; then
  curl -L -o office.apk "https://f-droid.org/repo/org.documentfoundation.libreoffice_$CODE.apk" || true
  if [ -s office.apk ]; then
    sudo mkdir -p "$S/app/Office"
    sudo cp office.apk "$S/app/Office/Office.apk"
  fi
fi

# شاشتا الإقلاع
mkdir -p bootanim/part0 bootanim/part1
convert "$LOGO" -resize 900x900 -background black -gravity center -extent 1920x1080 bootanim/part0/frame.png
for i in $(seq -w 1 30); do cp bootanim/part0/frame.png bootanim/part0/frame$i.png; done
convert "$OWNER" -resize 1920x1080 -background black -gravity center -extent 1920x1080 bootanim/part1/frame.png
printf "1920 1080 10\np 1 0 part0\np 0 0 part1\n" > bootanim/desc.txt
(cd bootanim && zip -0 -r ../bootanimation.zip desc.txt part0 part1 >/dev/null)
sudo mkdir -p "$S/media"
sudo cp bootanimation.zip "$S/media/bootanimation.zip"

# خلفية النظام والقفل نفسها
WALL=$(ls ../clock-logo-c.png 2>/dev/null | head -1)
if [ -n "$WALL" ]; then
  convert "$WALL" -resize 1920x1080 -background black -gravity center -extent 1920x1080 wallpaper.jpg
  sudo cp wallpaper.jpg "$S/media/wallpaper.jpg" || true
  FW=$(sudo find "$S" -name "framework-res.apk" | head -1)
  if [ -n "$FW" ]; then
    mkdir -p fw/res/drawable-nodpi
    cp wallpaper.jpg fw/res/drawable-nodpi/default_wallpaper.jpg
    (cd fw && zip -r "$OLDPWD/$FW" res >/dev/null) || true
  fi
fi

sudo umount sys
mksquashfs sfs iso/system.sfs -noappend -comp gzip
xorriso -as mkisofs -o ../out/ClockOS.iso -b boot/grub/i386-pc/eltorito.img -c boot/boot.cat -no-emul-boot -boot-load-size 4 -boot-info-table --grub2-boot-info --grub2-mbr iso/boot/grub/i386-pc/boot_hybrid.img -eltorito-alt-boot -e boot/grub/efi.img -no-emul-boot -isohybrid-gpt-basdat -V "ClockOS" iso || \
xorriso -as mkisofs -o ../out/ClockOS.iso -V "ClockOS" iso
ls -lh ../out
