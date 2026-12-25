#!/bin/bash
set -e
sudo apt-get update -qq
sudo apt-get install -y -qq p7zip-full squashfs-tools xorriso qemu-system-x86 imagemagick erofs-utils netpbm adb aapt default-jdk >/dev/null
mkdir -p work iso out shots
cd work
wget -q -O bliss.iso "https://downloads.sourceforge.net/project/blissos-x86/Official/BlissOS16/Gapps/Generic/Bliss-v16.9.7-x86_64-OFFICIAL-gapps-20241011.iso"
cd ..
7z x -y -oiso work/bliss.iso >/dev/null
find iso -name "*.cfg" -exec sed -i 's/Bliss OS/Clock OS/g; s/BlissOS/ClockOS/g' {} +
find iso -name "*.cfg" -exec sed -i 's/console=tty0/quiet loglevel=0 console=tty0/g' {} +
SYS=$(ls iso/system.efs iso/system.sfs iso/system.img 2>/dev/null | head -1)
mkdir -p sysroot mnt
if echo "$SYS" | grep -q "sfs"; then unsquashfs -d sysroot "$SYS" >/dev/null; else sudo mount -o loop "$SYS" mnt; sudo cp -a --sparse=always mnt/. sysroot/; sudo umount mnt; fi
if [ -f sysroot/system.img ]; then sudo mount -o loop sysroot/system.img mnt; ROOT=mnt; else ROOT=sysroot; fi
sudo mkdir -p $ROOT/system/app/Nova
sudo cp "app-release (2).apk" $ROOT/system/app/Nova/Nova.apk
sudo chmod 644 $ROOT/system/app/Nova/Nova.apk
PKG=$(aapt dump badging "app-release (2).apk" | sed -n "s/package: name='\([^']*\)'.*/\1/p")
ACT=$(aapt dump badging "app-release (2).apk" | sed -n "s/launchable-activity: name='\([^']*\)'.*/\1/p")
echo "nova package: $PKG activity: $ACT"
mkdir -p bootanim/part0
convert clock-logo-c.png -resize 800x800 bootanim/part0/frame.png
printf "800 800 10\np 0 0 part0\n" > bootanim/desc.txt
cd bootanim && zip -0 -r ../bootanimation.zip desc.txt part0 >/dev/null && cd ..
sudo mkdir -p $ROOT/system/media
sudo cp bootanimation.zip $ROOT/system/media/bootanimation.zip
sudo cp clock-logo-c.png $ROOT/system/media/clock-logo-c.png
sudo find $ROOT -name "build.prop" -exec sh -c 'echo "ro.setupwizard.mode=DISABLED" >> "$1"; echo "ro.lockscreen.disable.default=true" >> "$1"' _ {} \; || true
sudo rm -rf $ROOT/system/priv-app/SetupWizard $ROOT/system/priv-app/Provision $ROOT/system/app/Provision
sudo find $ROOT/system -maxdepth 3 -iname "*taskbar*" -exec rm -rf {} + 2>/dev/null || true
sudo find $ROOT/system -maxdepth 3 -iname "*smartdock*" -exec rm -rf {} + 2>/dev/null || true
sync
if [ "$ROOT" = "mnt" ]; then sudo umount mnt; fi
cp sysroot/system.img out/ClockOS.img 2>/dev/null || cp "$SYS" out/ClockOS.img || true
if echo "$SYS" | grep -q "sfs"; then rm "$SYS"; mksquashfs sysroot "$SYS" -comp xz -noappend >/dev/null; elif echo "$SYS" | grep -q "efs"; then rm "$SYS"; mkfs.erofs -z lz4hc "$SYS" sysroot; fi
MAPS=()
while IFS= read -r f; do MAPS+=(-map "$f" "/${f#iso/}"); done < <(find iso -name "*.cfg")
xorriso -indev work/bliss.iso -outdev out/ClockOS.iso "${MAPS[@]}" -map "$SYS" "/$(basename $SYS)" -boot_image any replay
# بناء واجهة ClockOS.apk للهاتف
set +e
mkdir -p apk/res/drawable apk/src/com/clockos/launcher apk/gen apk/classes apk/dex
convert clock-logo-c.png -resize 512x512 apk/res/drawable/logo.png
cat > apk/AndroidManifest.xml <<'XML'
<manifest xmlns:android="http://schemas.android.com/apk/res/android" package="com.clockos.launcher">
<uses-sdk android:minSdkVersion="26" android:targetSdkVersion="34"/>
<application android:label="Clock OS" android:icon="@drawable/logo" android:theme="@android:style/Theme.Material.NoActionBar">
<activity android:name=".MainActivity" android:exported="true">
<intent-filter><action android:name="android.intent.action.MAIN"/><category android:name="android.intent.category.LAUNCHER"/><category android:name="android.intent.category.HOME"/><category android:name="android.intent.category.DEFAULT"/></intent-filter>
</activity></application></manifest>
XML
cat > apk/src/com/clockos/launcher/MainActivity.java <<'JAVA'
package com.clockos.launcher;
import android.app.Activity; import android.content.Intent; import android.graphics.Color; import android.net.Uri; import android.os.Bundle; import android.view.Gravity; import android.widget.*;
public class MainActivity extends Activity {
 Button btn(String t){ Button b=new Button(this); b.setText(t); b.setTextSize(20); b.setTextColor(Color.WHITE); b.setBackgroundColor(Color.DKGRAY); LinearLayout.LayoutParams p=new LinearLayout.LayoutParams(600,140); p.setMargins(0,20,0,0); b.setLayoutParams(p); return b; }
 protected void onCreate(Bundle s){ super.onCreate(s);
  LinearLayout l=new LinearLayout(this); l.setOrientation(LinearLayout.VERTICAL); l.setGravity(Gravity.CENTER); l.setBackgroundColor(Color.BLACK);
  ImageView iv=new ImageView(this); iv.setImageResource(R.drawable.logo); iv.setLayoutParams(new LinearLayout.LayoutParams(500,500)); l.addView(iv);
  TextView tv=new TextView(this); tv.setText("Clock OS"); tv.setTextSize(36); tv.setTextColor(Color.WHITE); tv.setGravity(Gravity.CENTER); l.addView(tv);
  Button nova=btn("Nova"); nova.setOnClickListener(v->{ try{ startActivity(new Intent(Intent.ACTION_VIEW, Uri.parse("https://www.google.com"))); }catch(Exception e){ Toast.makeText(this,"Nova",Toast.LENGTH_SHORT).show(); } }); l.addView(nova);
  Button nabdh=btn("Nabdh"); nabdh.setOnClickListener(v->Toast.makeText(this,"Nabdh",Toast.LENGTH_SHORT).show()); l.addView(nabdh);
  Button store=btn("Store  .fdod / .mdod"); store.setOnClickListener(v->Toast.makeText(this,"Clock Store",Toast.LENGTH_SHORT).show()); l.addView(store);
  setContentView(l); }
}
JAVA
BT=$(ls -d $ANDROID_HOME/build-tools/* | sort -V | tail -1)
AJ=$(ls $ANDROID_HOME/platforms/android-*/android.jar | sort -V | tail -1)
echo "build-tools: $BT android.jar: $AJ"
$BT/aapt2 compile --dir apk/res -o apk/res.zip
$BT/aapt2 link -o apk/unsigned.apk -I $AJ --manifest apk/AndroidManifest.xml apk/res.zip --java apk/gen
javac -cp $AJ -d apk/classes $(find apk/gen apk/src -name "*.java")
$BT/d8 --lib $AJ --output apk/dex $(find apk/classes -name "*.class")
cd apk/dex && zip -q ../unsigned.apk classes.dex && cd ../..
$BT/zipalign -f 4 apk/unsigned.apk apk/aligned.apk
keytool -genkeypair -keystore apk/key.jks -alias clock -keyalg RSA -keysize 2048 -validity 10000 -storepass clockos -keypass clockos -dname "CN=Clock OS" >/dev/null 2>&1
$BT/apksigner sign --ks apk/key.jks --ks-pass pass:clockos --key-pass pass:clockos --out out/ClockOS.apk apk/aligned.apk
cp out/ClockOS.apk out/Nova.apk
ls -lh out
set -e
sudo chmod 666 /dev/kvm || true
qemu-system-x86_64 -enable-kvm -cpu host -machine q35 -m 6144 -smp 4 -vga virtio -device virtio-tablet-pci -usb -device usb-kbd -netdev user,id=net0,hostfwd=tcp::5555-:5555 -device virtio-net-pci,netdev=net0 -cdrom out/ClockOS.iso -boot d -display none -monitor unix:/tmp/mon,server,nowait > qemu.log 2>&1 &
sleep 25
echo "sendkey ret" | socat - UNIX-CONNECT:/tmp/mon || true
for i in 1 2 3 4 5 6; do sleep 45; echo "screendump shots/shot$i.ppm" | socat - UNIX-CONNECT:/tmp/mon || true; pnmtopng shots/shot$i.ppm > shots/shot$i.png || true; done
adb connect localhost:5555 || true
sleep 5
adb shell pm list packages | grep -i "$PKG" || echo "NOVA NOT FOUND"
adb shell cmd package set-home-activity com.android.launcher3/com.android.launcher3.uioverrides.QuickstepLauncher || true
adb shell input keyevent 3 || true
sleep 5
echo "screendump shots/shot7.ppm" | socat - UNIX-CONNECT:/tmp/mon || true
pnmtopng shots/shot7.ppm > shots/shot7.png || true
adb shell am start -n "$PKG/$ACT" || true
sleep 20
echo "screendump shots/shot8.ppm" | socat - UNIX-CONNECT:/tmp/mon || true
pnmtopng shots/shot8.ppm > shots/shot8.png || true
cp shots/*.png out/ || true
ls -lh out
