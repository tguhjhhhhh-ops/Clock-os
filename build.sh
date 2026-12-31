#!/bin/bash
set -x
sudo apt-get update
sudo apt-get install -y p7zip-full squashfs-tools xorriso imagemagick zip unzip curl python3 file erofs-utils e2fsprogs aapt zipalign
ls -lh ..
mkdir -p work out
cd work
curl -L --fail -o bliss.iso "https://sourceforge.net/projects/blissos-x86/files/Official/BlissOS16/Gapps/Generic/Bliss-v16.9.7-x86_64-OFFICIAL-gapps-20241011.iso/download"
ls -lh bliss.iso
SIZE=$(stat -c%s bliss.iso)
if [ "$SIZE" -lt 2000000000 ]; then echo "BASE TOO SMALL $SIZE"; exit 1; fi
mkdir -p iso && 7z x -y bliss.iso -oiso >/dev/null
ls -lh iso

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

mkdir -p partner/res/xml
X=0
{
echo '<favorites xmlns:launcher="http://schemas.android.com/apk/res-auto/com.android.launcher3">'
for apk in ../F-Droid.apk ../uptodown*.apk ../app-release*.apk ../*15*.apk; do
  [ -f "$apk" ] || continue
  PKG=$(aapt dump badging "$apk" 2>/dev/null | sed -n "s/^package: name='\([^']*\)'.*/\1/p")
  ACT=$(aapt dump badging "$apk" 2>/dev/null | sed -n "s/^launchable-activity: name='\([^']*\)'.*/\1/p")
  echo "desktop $apk $PKG $ACT"
  if [ -n "$PKG" ] && [ -n "$ACT" ]; then
    echo "  <favorite launcher:packageName=\"$PKG\" launcher:className=\"$ACT\" launcher:screen=\"0\" launcher:x=\"$X\" launcher:y=\"0\"/>"
    X=$((X+1))
  fi
done
echo '</favorites>'
} > partner/res/xml/default_layout.xml
cat partner/res/xml/default_layout.xml
cat > partner/AndroidManifest.xml <<'EOF'
<manifest xmlns:android="http://schemas.android.com/apk/res/android" package="com.android.partnerbrowsercustomizations" android:versionCode="1" android:versionName="1.0">
  <uses-sdk android:minSdkVersion="21" android:targetSdkVersion="33"/>
  <application android:label="ClockOS Partner" android:hasCode="false"/>
</manifest>
EOF
aapt package -f -M partner/AndroidManifest.xml -S partner/res -F partner-unsigned.apk || true
if [ -f partner-unsigned.apk ]; then
  zipalign -f 4 partner-unsigned.apk partner.apk || cp partner-unsigned.apk partner.apk
  sudo mkdir -p "$S/app/ClockOSPartner"
  sudo cp partner.apk "$S/app/ClockOSPartner/ClockOSPartner.apk"
  sudo chmod 644 "$S/app/ClockOSPartner/ClockOSPartner.apk"
fi

mkdir -p bootanim/part0 bootanim/part1
if [ -n "$LOGO" ]; then
  convert "$LOGO" -resize 900x900 -background black -gravity center -extent 1920x1080 bootanim/part0/frame.png
else
  convert -size 1920x1080 xc:black -fill white -gravity center -pointsize 120 -annotate 0 "Clock OS" bootanim/part0/frame.png
fi
for i in $(seq -w 1 30); do cp bootanim/part0/frame.png bootanim/part0/frame$i.png; done
if [ -n "$OWNER" ]; then
  convert "$OWNER" -resize 1920x1080 -background black -gravity center -extent 1920x1080 bootanim/part1/frame.png
else
  convert -size 1920x1080 xc:black -fill white -gravity center -pointsize 80 -annotate 0 "Made in Iraq" bootanim/part1/frame.png
fi
printf "1920 1080 10\np 1 0 part0\np 0 0 part1\n" > bootanim/desc.txt
(cd bootanim && zip -0 -r ../bootanimation.zip desc.txt part0 part1 >/dev/null)
sudo mkdir -p "$S/media"
sudo cp bootanimation.zip "$S/media/bootanimation.zip"

sudo umount sys
mkfs.erofs -zlz4hc new.efs staging
mv new.efs iso/system.efs
ls -lh iso/system.efs
xorriso -indev bliss.iso -outdev ../out/ClockOS.iso -boot_image any replay -overwrite on -map iso / -volid "ClockOS" -commit
ls -lh ../out
OUTSIZE=$(stat -c%s ../out/ClockOS.iso)
if [ "$OUTSIZE" -lt 2000000000 ]; then echo "OUTPUT TOO SMALL $OUTSIZE"; exit 1; fi
