#!/bin/bash
set -e
sudo apt-get update -qq
sudo apt-get install -y -qq p7zip-full squashfs-tools xorriso qemu-system-x86 imagemagick erofs-utils >/dev/null
mkdir -p work iso out shots
cd work
wget -q -O bliss.iso "https://downloads.sourceforge.net/project/blissos-x86/Official/BlissOS16/Gapps/Generic/Bliss-v16.9.7-x86_64-OFFICIAL-gapps-20241011.iso"
cd ..
7z x -y -oiso work/bliss.iso >/dev/null
ls -la iso
# اخفاء كتابات الاقلاع وتغيير الاسم
find iso -name "*.cfg" -exec sed -i 's/Bliss OS/Clock OS/g; s/BlissOS/ClockOS/g' {} +
find iso -name "*.cfg" -exec sed -i 's/console=tty0/quiet loglevel=0 console=tty0/g' {} +
# فك ملف النظام
SYS=$(ls iso/system.efs iso/system.sfs iso/system.img 2>/dev/null | head -1)
echo "system file: $SYS"
mkdir -p sysroot mnt
if echo "$SYS" | grep -q "sfs"; then unsquashfs -d sysroot "$SYS" >/dev/null; else sudo mount -o loop "$SYS" mnt; sudo cp -a mnt/. sysroot/; sudo umount mnt; fi
ls sysroot
if [ -f sysroot/system.img ]; then sudo mount -o loop sysroot/system.img mnt; ROOT=mnt; else ROOT=sysroot; fi
ls $ROOT
# تثبيت نوفا داخل النظام
sudo mkdir -p $ROOT/system/app/Nova
sudo cp "app-release (2).apk" $ROOT/system/app/Nova/Nova.apk
sudo chmod 644 $ROOT/system/app/Nova/Nova.apk
# شعار C بشاشة الاقلاع
mkdir -p bootanim/part0
convert clock-logo-c.png -resize 800x800 bootanim/part0/frame.png
printf "800 800 10\np 0 0 part0\n" > bootanim/desc.txt
cd bootanim && zip -0 -r ../bootanimation.zip desc.txt part0 >/dev/null && cd ..
sudo mkdir -p $ROOT/system/media
sudo cp bootanimation.zip $ROOT/system/media/bootanimation.zip
sudo cp clock-logo-c.png $ROOT/system/media/clock-logo-c.png
sync
if [ "$ROOT" = "mnt" ]; then sudo umount mnt; fi
# اعادة تجميع ملف النظام
if echo "$SYS" | grep -q "sfs"; then rm "$SYS"; mksquashfs sysroot "$SYS" -comp xz -noappend >/dev/null; elif echo "$SYS" | grep -q "efs"; then rm "$SYS"; mkfs.erofs "$SYS" sysroot; fi
# بناء الايزو
xorriso -as mkisofs -o out/ClockOS.iso -b boot/grub/i386-pc/eltorito.img -no-emul-boot -boot-load-size 4 -boot-info-table --grub2-boot-info -eltorito-alt-boot -e boot/grub/efi.img -no-emul-boot -isohybrid-gpt-basdat iso || xorriso -as mkisofs -o out/ClockOS.iso iso
ls -lh out
# تصوير سطح المكتب
qemu-system-x86_64 -enable-kvm -m 4096 -smp 2 -cdrom out/ClockOS.iso -boot d -display none -monitor unix:/tmp/mon,server,nowait &
sleep 20
echo "sendkey ret" | socat - UNIX-CONNECT:/tmp/mon || true
for i in 1 2 3; do sleep 60; echo "screendump shots/shot$i.ppm" | socat - UNIX-CONNECT:/tmp/mon || true; convert shots/shot$i.ppm shots/shot$i.png || true; done
cp shots/*.png out/ || true
ls -lh out
