#!/bin/bash
set -e
sudo apt-get update -qq
sudo apt-get install -y -qq p7zip-full squashfs-tools xorriso qemu-system-x86 imagemagick erofs-utils netpbm adb aapt >/dev/null
mkdir -p work iso out shots
cd work
wget -q -O bliss.iso "https://downloads.sourceforge.net/project/blissos-x86/Official/BlissOS16/Gapps/Generic/Bliss-v16.9.7-x86_64-OFFICIAL-gapps-20241011.iso"
cd ..
7z x -y -oiso work/bliss.iso >/dev/null
find iso -name "*.cfg" -exec sed -i 's/Bliss OS/Clock OS/g; s/BlissOS/ClockOS/g' {} +
find iso -name "*.cfg" -exec sed -i 's/console=tty0/quiet loglevel=0 console=tty0/g' {} +
SYS=$(ls iso/system.efs iso/system.sfs iso/system.img 2>/dev/null | head -1)
echo "system file: $SYS"
mkdir -p sysroot mnt
if echo "$SYS" | grep -q "sfs"; then unsquashfs -d sysroot "$SYS" >/dev/null; else sudo mount -o loop "$SYS" mnt; sudo cp -a --sparse=always mnt/. sysroot/; sudo umount mnt; fi
if [ -f sysroot/system.img ]; then sudo mount -o loop sysroot/system.img mnt; ROOT=mnt; else ROOT=sysroot; fi
sudo mkdir -p $ROOT/system/app/Nova
sudo cp "app-release (2).apk" $ROOT/system/app/Nova/Nova.apk
sudo chmod 644 $ROOT/system/app/Nova/Nova.apk
aapt dump badging "app-release (2).apk" | head -5
PKG=$(aapt dump badging "app-release (2).apk" | sed -n "s/package: name='\([^']*\)'.*/\1/p")
echo "nova package: $PKG"
echo "$PKG" > out/nova-package.txt
mkdir -p bootanim/part0
convert clock-logo-c.png -resize 800x800 bootanim/part0/frame.png
printf "800 800 10\np 0 0 part0\n" > bootanim/desc.txt
cd bootanim && zip -0 -r ../bootanimation.zip desc.txt part0 >/dev/null && cd ..
sudo mkdir -p $ROOT/system/media
sudo cp bootanimation.zip $ROOT/system/media/bootanimation.zip
sudo cp clock-logo-c.png $ROOT/system/media/clock-logo-c.png
sudo find $ROOT -name "build.prop" -exec sh -c 'echo "ro.setupwizard.mode=DISABLED" >> "$1"; echo "ro.lockscreen.disable.default=true" >> "$1"' _ {} \; || true
sudo rm -rf $ROOT/system/priv-app/SetupWizard $ROOT/system/priv-app/Provision $ROOT/system/app/Provision || true
sync
if [ "$ROOT" = "mnt" ]; then sudo umount mnt; fi
if echo "$SYS" | grep -q "sfs"; then rm "$SYS"; mksquashfs sysroot "$SYS" -comp xz -noappend >/dev/null; elif echo "$SYS" | grep -q "efs"; then rm "$SYS"; mkfs.erofs -z lz4hc "$SYS" sysroot; fi
MAPS=()
while IFS= read -r f; do MAPS+=(-map "$f" "/${f#iso/}"); done < <(find iso -name "*.cfg")
xorriso -indev work/bliss.iso -outdev out/ClockOS.iso "${MAPS[@]}" -map "$SYS" "/$(basename $SYS)" -boot_image any replay
ls -lh out
sudo chmod 666 /dev/kvm || true
qemu-system-x86_64 -enable-kvm -cpu host -machine q35 -m 6144 -smp 4 -vga virtio -device virtio-tablet-pci -usb -device usb-kbd -netdev user,id=net0,hostfwd=tcp::5555-:5555 -device virtio-net-pci,netdev=net0 -cdrom out/ClockOS.iso -boot d -display none -monitor unix:/tmp/mon,server,nowait > qemu.log 2>&1 &
sleep 25
echo "sendkey ret" | socat - UNIX-CONNECT:/tmp/mon || true
for i in 1 2 3 4 5 6; do sleep 45; echo "screendump shots/shot$i.ppm" | socat - UNIX-CONNECT:/tmp/mon || true; pnmtopng shots/shot$i.ppm > shots/shot$i.png || true; done
adb connect localhost:5555 || true
sleep 5
adb devices || true
adb shell pm list packages | grep -i "$PKG" > out/nova-check.txt || echo "nova not found by adb" > out/nova-check.txt
cat out/nova-check.txt
adb shell monkey -p "$PKG" -c android.intent.category.LAUNCHER 1 || true
sleep 20
echo "screendump shots/shot7.ppm" | socat - UNIX-CONNECT:/tmp/mon || true
pnmtopng shots/shot7.ppm > shots/shot7.png || true
cp shots/*.png out/ || true
ls -lh out
