#!/bin/bash
set -e
sudo apt-get update -qq
sudo apt-get install -y -qq imagemagick default-jdk zip >/dev/null
yes | $ANDROID_HOME/cmdline-tools/latest/bin/sdkmanager "platforms;android-34" "build-tools;34.0.0" "build-tools;30.0.3" >/dev/null
mkdir -p out apk/res/drawable apk/src/com/clockos/launcher apk/gen apk/classes apk/dex
convert clock-logo-c.png -resize 512x512 apk/res/drawable/logo.png
cp MainActivity.java apk/src/com/clockos/launcher/MainActivity.java
cat > apk/AndroidManifest.xml <<'XML'
<manifest xmlns:android="http://schemas.android.com/apk/res/android" package="com.clockos.launcher" android:versionCode="4" android:versionName="2.0">
<uses-sdk android:minSdkVersion="26" android:targetSdkVersion="34"/>
<queries><intent><action android:name="android.intent.action.MAIN"/><category android:name="android.intent.category.LAUNCHER"/></intent></queries>
<application android:label="Clock OS" android:icon="@drawable/logo" android:theme="@android:style/Theme.Material.NoActionBar">
<activity android:name=".MainActivity" android:exported="true" android:launchMode="singleTask" android:stateNotNeeded="true">
<intent-filter><action android:name="android.intent.action.MAIN"/><category android:name="android.intent.category.LAUNCHER"/><category android:name="android.intent.category.HOME"/><category android:name="android.intent.category.DEFAULT"/></intent-filter>
</activity></application></manifest>
XML
BT=$ANDROID_HOME/build-tools/34.0.0
AJ=$ANDROID_HOME/platforms/android-34/android.jar
$BT/aapt2 compile --dir apk/res -o apk/res.zip
$BT/aapt2 link --version-code 4 --version-name 2.0 -o apk/unsigned.apk -I $AJ --manifest apk/AndroidManifest.xml apk/res.zip --java apk/gen
javac -g --release 8 -cp $AJ -d apk/classes $(find apk/gen apk/src -name "*.java")
$ANDROID_HOME/build-tools/30.0.3/dx --dex --min-sdk-version=26 --output=apk/dex/classes.dex apk/classes
cd apk/dex && zip -q ../unsigned.apk classes.dex && cd ../..
$BT/zipalign -f 4 apk/unsigned.apk apk/aligned.apk
keytool -genkeypair -keystore apk/key.jks -alias clock -keyalg RSA -keysize 2048 -validity 10000 -storepass clockos -keypass clockos -dname "CN=Clock OS" >/dev/null 2>&1
$BT/apksigner sign --v1-signing-enabled true --v2-signing-enabled true --v3-signing-enabled true --ks apk/key.jks --ks-pass pass:clockos --key-pass pass:clockos --out out/ClockOS.apk apk/aligned.apk
$BT/apksigner verify --verbose out/ClockOS.apk
$BT/aapt dump badging out/ClockOS.apk | head -3
ls -lh out
