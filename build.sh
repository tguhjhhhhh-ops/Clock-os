#!/bin/bash
set -x
sudo apt-get update
sudo apt-get install -y p7zip-full squashfs-tools xorriso imagemagick zip unzip curl python3 file erofs-utils e2fsprogs
ls -lh ..
mkdir -p work out
cd work
curl -L --fail -o bliss.iso "https://sourceforge.net/projects/blissos-x86/files/Official/BlissOS16/Gapps/Generic/Bliss-v16.9.7-x86_64-OFFICIAL-gapps-20241011.iso/download"
ls -lh bliss.iso
SIZE=$(stat -c%s bliss.iso)
if [ "$SIZE" -lt 2000000000 ]; then echo "BASE TOO SMALL $SIZE"; exit 1; fi
mkdir -p iso && 7z x -y bliss.iso -oiso >/dev/null
ls -lh iso
find iso -iname "*.efi" -o -iname "efi.img" -o -iname "eltorito*"

LOGO=""; OWNER=""
for f in ../*.png ../*.jpg ../*.jpeg ../*.webp; do
  [ -f "$f" ] || continue
  W=$(identify -format "%w" "$f" 2>/dev/null || echo 0)
  H=$(identify -format "%h" "$f" 2>/dev/null || echo 0)
  echo "$f ${W}x${H}"
  [ "$W" -gt 0 ] || continue
  if [ "$W" -gt $((H*13/10)) ]; then OWNER="$f"; else LOGO="$f"; fi
done
echo "LOGO=$LOGO OWNER=$OWNER"

find iso -name "*.cfg" -exec sed -i 's/Bliss OS/Clock OS/g; s/BlissOS/Clock OS/g; s/Bliss/Clock OS/g' {} +
find iso -name "*.cfg" -exec sed -i 's|\(linux.*\)|\1 quiet loglevel=0|' {} +
for p in $(find iso -name "*.png" | grep -i -E "grub|theme|background|splash"); do
  convert -size 1920x1080 xc:black "$p" || true
done

INITRD=$(find iso -name "initrd.img" | head -1)
if [ -n "$INITRD" ]; then
  INITRD=$(realpath "$INITRD")
  mkdir -p initrd && cd initrd
  zcat "$INITRD" | cpio -idmv || true
  for f in $(grep -rl -i "bliss" . 2>/dev/null); do
    sed -i '/[Bb]liss/d' "$f" || true
  done
  find . | cpio -o -H newc | gzip > "$INITRD"
  cd ..
fi

mkdir -p efs sys staging
sudo mount -o loop,ro iso/system.efs efs
ls -lh efs
cp efs/system.img staging/system.img
cp efs/system_image_info.txt staging/ 2>/dev/null || true
sudo umount efs
chmod +w staging/system.img
truncate -s +600M staging/system.img
e2fsck -f -y staging/system.img || true
resize2fs staging/system.img
sudo mount -o loop staging/system.img sys
ls sys
S=sys/system
[ -d "$S" ] || S=sys
ls "$S"
if [ ! -d "$S/app" ]; then echo "SYSTEM NOT MOUNTED"; exit 1; fi

sudo find "$S" -iname "*taskbar*" -o -iname "*smartdock*" -o -iname "*smart-dock*" -o -iname "*aboutbliss*" -o -iname "*blissify*" | while read f; do
  echo "remove $f"; sudo rm -rf "$f"
done
sudo find "$S/app" "$S/priv-app" -maxdepth 1 -iname "Launcher3*" -exec rm -rf {} + 2>/dev/null || true

for p in $(sudo find "$S" -name "build.prop"); do
  sudo sed -i 's/Bliss OS/Clock OS/g; s/BlissOS/Clock OS/g' "$p" || true
  echo "ro.clockos.owner=Abdulrahman Ibrahim" | sudo tee -a "$p" >/dev/null
  echo "ro.clockos.made=Made in Iraq" | sudo tee -a "$p" >/dev/null
done

addapp() {
  src=$(ls $1 2>/dev/null | head -1)
  if [ -n "$src" ]; then
    echo "app $2 $src"
    sudo mkdir -p "$S/app/$2"
    sudo cp "$src" "$S/app/$2/$2.apk"
    sudo chmod 644 "$S/app/$2/$2.apk"
  else
    echo "missing $2"
  fi
}
addapp "../F-Droid.apk" FDroid
addapp "../uptodown*.apk" WinTop
addapp "../app-release*.apk" Nova
addapp "../*15*.apk" Moraslti

mkdir -p bootanim/part0 bootanim/part1
if [ -n "$LOGO" ]; then
  convert "$LOGO" -resize 900x900 -background black -gravity center -extent 1080x1920 bootanim/part0/frame.png
else
  convert -size 1080x1920 xc:black -fill white -gravity center -pointsize 120 -annotate 0 "Clock OS" bootanim/part0/frame.png
fi
for i in $(seq -w 1 30); do cp bootanim/part0/frame.png bootanim/part0/frame$i.png; done
if [ -n "$OWNER" ]; then
  convert "$OWNER" -resize 1080x1920 -background black -gravity center -extent 1080x1920 bootanim/part1/frame.png
else
  convert -size 1080x1920 xc:black -fill white -gravity south -pointsize 80 -annotate 0 "Made in Iraq" bootanim/part1/frame.png
fi
printf "1920 1080 10\np 1 0 part0\np 0 0 part1\n" > bootanim/desc.txt
(cd bootanim && zip -0 -r ../bootanimation.zip desc.txt part0 part1 >/dev/null)
sudo mkdir -p "$S/media"
sudo cp bootanimation.zip "$S/media/bootanimation.zip"

if [ -n "$LOGO" ]; then
  convert "$LOGO" -resize 1080x1920 wallpaper.jpg
  sudo cp wallpaper.jpg "$S/media/wallpaper.jpg" || true
  FW=$(sudo find "$S" -name "framework-res.apk" | head -1)
  if [ -n "$FW" ]; then
    mkdir -p fw/res/drawable-nodpi
    cp wallpaper.jpg fw/res/drawable-nodpi/default_wallpaper.jpg
    (cd fw && zip -r "$OLDPWD/$FW" res >/dev/null)
  fi
fi

sudo umount sys
mkfs.erofs -zlz4hc new.efs staging
mv new.efs iso/system.efs
ls -lh iso/system.efs
xorriso -indev bliss.iso -outdev ../out/ClockOS.iso -boot_image any replay -overwrite on -map iso / -volid "ClockOS" -commit
ls -lh ../out
OUTSIZE=$(stat -c%s ../out/ClockOS.iso)
if [ "$OUTSIZE" -lt 2000000000 ]; then echo "OUTPUT TOO SMALL $OUTSIZE"; exit 1; fi
