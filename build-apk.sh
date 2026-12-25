#!/bin/bash
set -e
sudo apt-get update -qq
sudo apt-get install -y -qq imagemagick aapt default-jdk zip >/dev/null
mkdir -p out apk/res/drawable apk/src/com/clockos/launcher apk/gen apk/classes apk/dex
convert clock-logo-c.png -resize 512x512 apk/res/drawable/logo.png
cat > apk/AndroidManifest.xml <<'XML'
<manifest xmlns:android="http://schemas.android.com/apk/res/android" package="com.clockos.launcher" android:versionCode="1" android:versionName="1.0">
<uses-sdk android:minSdkVersion="21" android:targetSdkVersion="33"/>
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
$BT/aapt2 link --version-code 1 --version-name 1.0 -o apk/unsigned.apk -I $AJ --manifest apk/AndroidManifest.xml apk/res.zip --java apk/gen
javac -source 8 -target 8 -cp $AJ -d apk/classes $(find apk/gen apk/src -name "*.java")
$BT/d8 --min-api 21 --lib $AJ --output apk/dex $(find apk/classes -name "*.class")
cd apk/dex && zip -q ../unsigned.apk classes.dex && cd ../..
$BT/zipalign -f 4 apk/unsigned.apk apk/aligned.apk
keytool -genkeypair -keystore apk/key.jks -alias clock -keyalg RSA -keysize 2048 -validity 10000 -storepass clockos -keypass clockos -dname "CN=Clock OS" >/dev/null 2>&1
$BT/apksigner sign --v1-signing-enabled true --v2-signing-enabled true --v3-signing-enabled true --ks apk/key.jks --ks-pass pass:clockos --key-pass pass:clockos --out out/ClockOS.apk apk/aligned.apk
$BT/apksigner verify --verbose out/ClockOS.apk
aapt dump badging out/ClockOS.apk | head -5
ls -lh out
