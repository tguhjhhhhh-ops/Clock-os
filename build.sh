#!/bin/bash
set -ex
sudo apt-get update -qq
sudo apt-get install -y -qq p7zip-full squashfs-tools xorriso imagemagick erofs-utils aapt zip
mkdir -p work iso out sysroot mnt
cd work
wget -q -O bliss.iso "https://downloads.sourceforge.net/project/blissos-x86/Official/BlissOS16/Gapps/Generic/Bliss-v16.9.7-x86_64-OFFICIAL-gapps-20241011.iso"
cd ..
ls -lh *.apk
7z x -y -oiso work/bliss.iso >/dev/null
find iso -name "*.cfg" -exec sed -i 's/Bliss OS/Clock OS/g; s/BlissOS/ClockOS/g' {} +
SYS=$(ls iso/system.efs iso/system.sfs iso/system.img 2>/dev/null | head -1)
echo "SYS=$SYS"
if echo "$SYS" | grep -q sfs; then unsquashfs -d sysroot "$SYS" >/dev/null; else sudo mount -o loop "$SYS" mnt; sudo cp -a mnt/. sysroot/; sudo umount mnt; fi
ROOT=sysroot
if [ -f sysroot/system.img ]; then sudo mount -o loop sysroot/system.img mnt; ROOT=mnt; fi
ls $ROOT/system/app | head -30
addapp(){
  F=$(ls $1 2>/dev/null | head -1)
  if [ -z "$F" ]; then echo "MISSING APP $2 pattern $1"; ls -lh *.apk; exit 1; fi
  echo "ADDAPP $2 from $F"
  aapt dump badging "$F" | head -5 || true
  sudo mkdir -p $ROOT/system/app/$2
  sudo cp "$F" $ROOT/system/app/$2/$2.apk
  sudo chmod 755 $ROOT/system/app/$2
  sudo chmod 644 $ROOT/system/app/$2/$2.apk
  ls -lh $ROOT/system/app/$2/
}
addapp "app-release*.apk" Nova
addapp "F-Droid.apk" FDroid
addapp "*15*.apk" Moraslti
addapp "uptodown*.apk" WinTop
ls -lh $ROOT/system/app/FDroid $ROOT/system/app/Moraslti $ROOT/system/app/WinTop
WALL=$(ls file_*.png file_*.jpg file_*.jpeg 2>/dev/null | head -1)
echo "wallpaper: $WALL"
sudo mkdir -p $ROOT/system/media
if [ -n "$WALL" ]; then convert "$WALL" -resize 1920x1080^ -gravity center -extent 1920x1080 wallpaper.jpg; sudo cp wallpaper.jpg $ROOT/system/media/wallpaper.jpg; sudo find $ROOT -name "default_wallpaper*" -exec cp wallpaper.jpg {} \; 2>/dev/null || true; else cp clock-logo-c.png wallpaper.jpg; fi
mkdir -p bootanim/part0
convert clock-logo-c.png -resize 800x800 bootanim/part0/frame.png
printf "800 800 10\np 0 0 part0\n" > bootanim/desc.txt
cd bootanim && zip -0 -r ../bootanimation.zip desc.txt part0 >/dev/null && cd ..
sudo cp bootanimation.zip $ROOT/system/media/bootanimation.zip
sudo cp clock-logo-c.png $ROOT/system/media/clock-logo-c.png
sudo find $ROOT -name "build.prop" -exec sh -c 'echo "ro.setupwizard.mode=DISABLED" >> "$1"' _ {} \;
sudo rm -rf $ROOT/system/priv-app/SetupWizard $ROOT/system/priv-app/Provision $ROOT/system/app/Provision
mkdir -p apk/res/drawable-nodpi apk/src/com/clockos/launcher apk/gen apk/classes apk/dex
convert clock-logo-c.png -resize 512x512 apk/res/drawable-nodpi/logo.png
convert wallpaper.jpg -resize 1280x720 apk/res/drawable-nodpi/wallpaper.jpg
cat > apk/AndroidManifest.xml <<'XML'
<manifest xmlns:android="http://schemas.android.com/apk/res/android" package="com.clockos.launcher">
<uses-sdk android:minSdkVersion="26" android:targetSdkVersion="34"/>
<application android:label="Clock OS" android:icon="@drawable/logo" android:theme="@android:style/Theme.Material.NoActionBar">
<activity android:name=".MainActivity" android:exported="true" android:screenOrientation="landscape">
<intent-filter><action android:name="android.intent.action.MAIN"/><category android:name="android.intent.category.LAUNCHER"/><category android:name="android.intent.category.HOME"/><category android:name="android.intent.category.DEFAULT"/></intent-filter>
</activity></application></manifest>
XML
cat > apk/src/com/clockos/launcher/MainActivity.java <<'JAVA'
package com.clockos.launcher;
import android.app.Activity;
import android.graphics.Color;
import android.os.Bundle;
import android.view.Gravity;
import android.widget.*;
public class MainActivity extends Activity {
 protected void onCreate(Bundle s){ super.onCreate(s);
  FrameLayout f=new FrameLayout(this);
  ImageView bg=new ImageView(this); bg.setImageResource(R.drawable.wallpaper); bg.setScaleType(ImageView.ScaleType.CENTER_CROP);
  f.addView(bg,new FrameLayout.LayoutParams(-1,-1));
  LinearLayout l=new LinearLayout(this); l.setOrientation(LinearLayout.VERTICAL); l.setGravity(Gravity.CENTER);
  TextClock tc=new TextClock(this); tc.setFormat12Hour("h:mm"); tc.setFormat24Hour("H:mm"); tc.setTextSize(90); tc.setTextColor(Color.WHITE); tc.setGravity(Gravity.CENTER); l.addView(tc);
  TextView tv=new TextView(this); tv.setText("Clock OS"); tv.setTextSize(28); tv.setTextColor(Color.WHITE); tv.setGravity(Gravity.CENTER); l.addView(tv);
  f.addView(l,new FrameLayout.LayoutParams(-1,-1));
  setContentView(f); }
}
JAVA
BT=$(ls -d $ANDROID_HOME/build-tools/* | sort -V | tail -1)
AJ=$(ls $ANDROID_HOME/platforms/android-*/android.jar | sort -V | tail -1)
$BT/aapt2 compile --dir apk/res -o apk/res.zip
$BT/aapt2 link -o apk/unsigned.apk -I $AJ --manifest apk/AndroidManifest.xml apk/res.zip --java apk/gen
javac -cp $AJ -d apk/classes $(find apk/gen apk/src -name "*.java")
$BT/d8 --lib $AJ --output apk/dex $(find apk/classes -name "*.class")
cd apk/dex && zip -q ../unsigned.apk classes.dex && cd ../..
$BT/zipalign -f 4 apk/unsigned.apk apk/aligned.apk
keytool -genkeypair -keystore apk/key.jks -alias clock -keyalg RSA -keysize 2048 -validity 10000 -storepass clockos -keypass clockos -dname "CN=Clock OS" >/dev/null 2>&1 || true
$BT/apksigner sign --ks apk/key.jks --ks-pass pass:clockos --key-pass pass:clockos --out out/ClockOS.apk apk/aligned.apk
sudo mkdir -p $ROOT/system/app/ClockLauncher
sudo cp out/ClockOS.apk $ROOT/system/app/ClockLauncher/ClockLauncher.apk
sudo chmod 644 $ROOT/system/app/ClockLauncher/ClockLauncher.apk
ls $ROOT/system/app
sync
if [ "$ROOT" = "mnt" ]; then sudo umount mnt; fi
ls -lh sysroot
if echo "$SYS" | grep -q sfs; then rm "$SYS"; mksquashfs sysroot "$SYS" -comp xz -noappend >/dev/null; elif echo "$SYS" | grep -q efs; then sudo mkfs.erofs -zlz4hc "$SYS.new" sysroot; mv "$SYS.new" "$SYS"; fi
ls -lh "$SYS"
MAPS=()
while IFS= read -r f; do MAPS+=(-map "$f" "/${f#iso/}"); done < <(find iso -name "*.cfg")
xorriso -indev work/bliss.iso -outdev out/ClockOS.iso "${MAPS[@]}" -map "$SYS" "/$(basename $SYS)" -boot_image any replay
ls -lh out
