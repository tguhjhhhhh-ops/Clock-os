#!/bin/bash
set -e
sudo apt-get update -qq
sudo apt-get install -y -qq imagemagick default-jdk zip >/dev/null
yes | $ANDROID_HOME/cmdline-tools/latest/bin/sdkmanager "platforms;android-34" "build-tools;34.0.0" >/dev/null
mkdir -p out apk/res/drawable apk/src/com/clockos/launcher apk/gen apk/classes apk/dex
convert clock-logo-c.png -resize 512x512 apk/res/drawable/logo.png
cat > apk/AndroidManifest.xml <<'XML'
<manifest xmlns:android="http://schemas.android.com/apk/res/android" package="com.clockos.launcher" android:versionCode="2" android:versionName="1.1">
<uses-sdk android:minSdkVersion="21" android:targetSdkVersion="34"/>
<queries><intent><action android:name="android.intent.action.MAIN"/><category android:name="android.intent.category.LAUNCHER"/></intent></queries>
<application android:label="Clock OS" android:icon="@drawable/logo" android:theme="@android:style/Theme.Material.NoActionBar">
<activity android:name=".MainActivity" android:exported="true" android:launchMode="singleTask" android:stateNotNeeded="true">
<intent-filter><action android:name="android.intent.action.MAIN"/><category android:name="android.intent.category.LAUNCHER"/><category android:name="android.intent.category.HOME"/><category android:name="android.intent.category.DEFAULT"/></intent-filter>
</activity></application></manifest>
XML
cat > apk/src/com/clockos/launcher/MainActivity.java <<'JAVA'
package com.clockos.launcher;
import android.app.Activity; import android.content.*; import android.content.pm.*; import android.graphics.Color; import android.net.Uri; import android.os.Bundle; import android.provider.Settings; import android.view.*; import android.widget.*;
import java.util.List;
public class MainActivity extends Activity {
 void openApp(String name){
  Intent main=new Intent(Intent.ACTION_MAIN); main.addCategory(Intent.CATEGORY_LAUNCHER);
  List<ResolveInfo> apps=getPackageManager().queryIntentActivities(main,0);
  for(ResolveInfo a:apps){ String label=a.loadLabel(getPackageManager()).toString();
   if(label.toLowerCase().contains(name.toLowerCase())){
    Intent i=new Intent(Intent.ACTION_MAIN); i.addCategory(Intent.CATEGORY_LAUNCHER);
    i.setComponent(new ComponentName(a.activityInfo.packageName,a.activityInfo.name));
    i.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK); startActivity(i); return; } }
  Toast.makeText(this,name+" not found",Toast.LENGTH_SHORT).show();
 }
 void openIntent(Intent i,String name){ try{ i.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK); startActivity(i); }catch(Exception e){ Toast.makeText(this,name,Toast.LENGTH_SHORT).show(); } }
 Button icon(String symbol,String label,View.OnClickListener click){
  Button b=new Button(this); b.setText(symbol+"\n"+label); b.setTextSize(13); b.setTextColor(Color.WHITE);
  b.setBackgroundColor(Color.argb(70,255,255,255)); b.setAllCaps(false);
  GridLayout.LayoutParams p=new GridLayout.LayoutParams(); p.width=0; p.height=260;
  p.columnSpec=GridLayout.spec(GridLayout.UNDEFINED,1f); p.setMargins(14,14,14,14); b.setLayoutParams(p);
  b.setOnClickListener(click); return b;
 }
 protected void onCreate(Bundle s){ super.onCreate(s);
  ScrollView scroll=new ScrollView(this); scroll.setBackgroundColor(Color.rgb(18,8,28));
  LinearLayout l=new LinearLayout(this); l.setOrientation(LinearLayout.VERTICAL); l.setPadding(40,90,40,40);
  TextClock clock=new TextClock(this); clock.setFormat24Hour("HH:mm"); clock.setFormat12Hour("h:mm");
  clock.setTextSize(92); clock.setTextColor(Color.rgb(238,220,255)); clock.setGravity(Gravity.CENTER); l.addView(clock);
  TextClock date=new TextClock(this); date.setFormat24Hour("EEE, MMM d"); date.setFormat12Hour("EEE, MMM d");
  date.setTextSize(20); date.setTextColor(Color.LTGRAY); date.setGravity(Gravity.CENTER); l.addView(date);
  TextView name=new TextView(this); name.setText("Clock OS 1.0"); name.setTextSize(16);
  name.setTextColor(Color.GRAY); name.setGravity(Gravity.CENTER); name.setPadding(0,10,0,50); l.addView(name);
  GridLayout grid=new GridLayout(this); grid.setColumnCount(4);
  grid.addView(icon("N","Nova",v->openApp("NOVA Browser")));
  grid.addView(icon("◉","Nabdh",v->openApp("Nabdh")));
  grid.addView(icon("C","Store",v->Toast.makeText(this,"Clock Store  .fdod / .mdod",Toast.LENGTH_SHORT).show()));
  grid.addView(icon("⚙","Settings",v->openIntent(new Intent(Settings.ACTION_SETTINGS),"Settings")));
  grid.addView(icon("☎","Phone",v->openIntent(new Intent(Intent.ACTION_DIAL),"Phone")));
  grid.addView(icon("✉","Messages",v->openIntent(new Intent(Intent.ACTION_VIEW,Uri.parse("sms:")),"Messages")));
  grid.addView(icon("◍","Camera",v->openIntent(new Intent("android.media.action.IMAGE_CAPTURE"),"Camera")));
  grid.addView(icon("▣","Files",v->openApp("Files")));
  l.addView(grid);
  TextView hint=new TextView(this); hint.setText("Press Home to return to Clock OS");
  hint.setTextColor(Color.DKGRAY); hint.setGravity(Gravity.CENTER); hint.setPadding(0,50,0,0); l.addView(hint);
  scroll.addView(l); setContentView(scroll);
 }
 public void onBackPressed(){}
}
JAVA
BT=$ANDROID_HOME/build-tools/34.0.0
AJ=$ANDROID_HOME/platforms/android-34/android.jar
$BT/aapt2 compile --dir apk/res -o apk/res.zip
$BT/aapt2 link --version-code 2 --version-name 1.1 -o apk/unsigned.apk -I $AJ --manifest apk/AndroidManifest.xml apk/res.zip --java apk/gen
javac -source 8 -target 8 -cp $AJ -d apk/classes $(find apk/gen apk/src -name "*.java")
$BT/d8 --min-api 21 --lib $AJ --output apk/dex $(find apk/classes -name "*.class")
cd apk/dex && zip -q ../unsigned.apk classes.dex && cd ../..
$BT/zipalign -f 4 apk/unsigned.apk apk/aligned.apk
keytool -genkeypair -keystore apk/key.jks -alias clock -keyalg RSA -keysize 2048 -validity 10000 -storepass clockos -keypass clockos -dname "CN=Clock OS" >/dev/null 2>&1
$BT/apksigner sign --v1-signing-enabled true --v2-signing-enabled true --v3-signing-enabled true --ks apk/key.jks --ks-pass pass:clockos --key-pass pass:clockos --out out/ClockOS.apk apk/aligned.apk
$BT/apksigner verify --verbose out/ClockOS.apk
$BT/aapt dump badging out/ClockOS.apk | head -3
ls -lh out
