#!/bin/bash
set -e
sudo apt-get update -qq
sudo apt-get install -y -qq imagemagick default-jdk zip >/dev/null
yes | $ANDROID_HOME/cmdline-tools/latest/bin/sdkmanager "platforms;android-34" "build-tools;34.0.0" "build-tools;30.0.3" >/dev/null
mkdir -p out apk/res/drawable apk/src/com/clockos/launcher apk/gen apk/classes apk/dex
convert clock-logo-c.png -resize 512x512 apk/res/drawable/logo.png
cat > apk/AndroidManifest.xml <<'XML'
<manifest xmlns:android="http://schemas.android.com/apk/res/android" package="com.clockos.launcher" android:versionCode="4" android:versionName="2.0">
<uses-sdk android:minSdkVersion="26" android:targetSdkVersion="34"/>
<queries><intent><action android:name="android.intent.action.MAIN"/><category android:name="android.intent.category.LAUNCHER"/></intent></queries>
<application android:label="Clock OS" android:icon="@drawable/logo" android:theme="@android:style/Theme.Material.NoActionBar">
<activity android:name=".MainActivity" android:exported="true" android:launchMode="singleTask" android:stateNotNeeded="true">
<intent-filter><action android:name="android.intent.action.MAIN"/><category android:name="android.intent.category.LAUNCHER"/><category android:name="android.intent.category.HOME"/><category android:name="android.intent.category.DEFAULT"/></intent-filter>
</activity></application></manifest>
XML
cat > apk/src/com/clockos/launcher/MainActivity.java <<'JAVA'
package com.clockos.launcher;
import android.app.*; import android.content.*; import android.content.pm.*; import android.graphics.*; import android.graphics.drawable.GradientDrawable; import android.net.Uri; import android.os.*; import android.provider.Settings; import android.text.*; import android.view.*; import android.widget.*;
import java.util.*;
public class MainActivity extends Activity {
 FrameLayout root; LinearLayout boot, lock, drawer; GridLayout drawerGrid; TextView battery;
 GradientDrawable bg(int c,int r){ GradientDrawable g=new GradientDrawable(); g.setColor(c); g.setCornerRadius(r); return g; }
 void fadeIn(View v){ v.setVisibility(View.VISIBLE); v.setAlpha(0f); v.animate().alpha(1f).setDuration(500).start(); }
 void fadeOut(View v){ v.animate().alpha(0f).setDuration(500).withEndAction(()->v.setVisibility(View.GONE)).start(); }
 void showBoot(){ fadeIn(boot); new Handler(Looper.getMainLooper()).postDelayed(()->fadeOut(boot),3000); }
 List<ResolveInfo> allApps(){
  Intent main=new Intent(Intent.ACTION_MAIN); main.addCategory(Intent.CATEGORY_LAUNCHER);
  List<ResolveInfo> apps=getPackageManager().queryIntentActivities(main,0);
  Collections.sort(apps,(a,b)->a.loadLabel(getPackageManager()).toString().compareToIgnoreCase(b.loadLabel(getPackageManager()).toString()));
  return apps;
 }
 void launch(ResolveInfo a){
  Intent i=new Intent(Intent.ACTION_MAIN); i.addCategory(Intent.CATEGORY_LAUNCHER);
  i.setComponent(new ComponentName(a.activityInfo.packageName,a.activityInfo.name));
  i.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK); startActivity(i);
 }
 void openApp(String name){
  for(ResolveInfo a:allApps()) if(a.loadLabel(getPackageManager()).toString().toLowerCase().contains(name.toLowerCase())){ launch(a); return; }
  Toast.makeText(this,name+" not found",Toast.LENGTH_SHORT).show();
 }
 void openIntent(Intent i,String name){ try{ i.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK); startActivity(i); }catch(Exception e){ Toast.makeText(this,name,Toast.LENGTH_SHORT).show(); } }
 Button icon(String symbol,String label,View.OnClickListener click){
  Button b=new Button(this); b.setText(symbol+"\n"+label); b.setTextSize(13); b.setTextColor(Color.WHITE);
  b.setBackground(bg(Color.argb(80,255,255,255),36)); b.setAllCaps(false);
  GridLayout.LayoutParams p=new GridLayout.LayoutParams(); p.width=0; p.height=250;
  p.columnSpec=GridLayout.spec(GridLayout.UNDEFINED,1f); p.setMargins(12,12,12,12); b.setLayoutParams(p);
  b.setOnClickListener(click); return b;
 }
 void fillDrawer(String filter){
  drawerGrid.removeAllViews();
  for(ResolveInfo a:allApps()){
   String label=a.loadLabel(getPackageManager()).toString();
   if(!filter.isEmpty() && !label.toLowerCase().contains(filter.toLowerCase())) continue;
   Button b=new Button(this); b.setText(label); b.setTextSize(12); b.setTextColor(Color.WHITE); b.setAllCaps(false);
   b.setBackground(bg(Color.argb(70,255,255,255),30));
   GridLayout.LayoutParams p=new GridLayout.LayoutParams(); p.width=0; p.height=210;
   p.columnSpec=GridLayout.spec(GridLayout.UNDEFINED,1f); p.setMargins(10,10,10,10); b.setLayoutParams(p);
   b.setOnClickListener(v->{ drawer.setVisibility(View.GONE); launch(a); });
   drawerGrid.addView(b);
  }
 }
 void powerMenu(){
  new AlertDialog.Builder(this).setTitle("Clock OS")
   .setItems(new String[]{"Restart","Lock","Cancel"},(d,w)->{
    if(w==0) showBoot(); else if(w==1) fadeIn(lock);
   }).show();
 }
 protected void onCreate(Bundle s){ super.onCreate(s);
  root=new FrameLayout(this);
  GradientDrawable wallpaper=new GradientDrawable(GradientDrawable.Orientation.TOP_BOTTOM,
   new int[]{Color.rgb(24,10,40),Color.rgb(8,8,18),Color.BLACK});
  ScrollView scroll=new ScrollView(this); scroll.setBackground(wallpaper);
  LinearLayout l=new LinearLayout(this); l.setOrientation(LinearLayout.VERTICAL); l.setPadding(36,36,36,36);
  LinearLayout status=new LinearLayout(this); status.setOrientation(LinearLayout.HORIZONTAL);
  TextClock st=new TextClock(this); st.setFormat24Hour("HH:mm"); st.setFormat12Hour("h:mm");
  st.setTextColor(Color.WHITE); st.setTextSize(15);
  st.setLayoutParams(new LinearLayout.LayoutParams(0,-2,1f)); status.addView(st);
  battery=new TextView(this); battery.setTextColor(Color.WHITE); battery.setTextSize(15); status.addView(battery);
  l.addView(status);
  Intent bat=registerReceiver(null,new IntentFilter(Intent.ACTION_BATTERY_CHANGED));
  if(bat!=null){ int level=bat.getIntExtra(BatteryManager.EXTRA_LEVEL,-1);
   int scale=bat.getIntExtra(BatteryManager.EXTRA_SCALE,100);
   battery.setText("Battery "+(level*100/scale)+"%"); }
  TextClock clock=new TextClock(this); clock.setFormat24Hour("HH:mm"); clock.setFormat12Hour("h:mm");
  clock.setTextSize(96); clock.setTextColor(Color.rgb(240,225,255)); clock.setGravity(Gravity.CENTER);
  clock.setPadding(0,50,0,0); l.addView(clock);
  TextClock date=new TextClock(this); date.setFormat24Hour("EEEE, d MMMM"); date.setFormat12Hour("EEEE, d MMMM");
  date.setTextSize(19); date.setTextColor(Color.LTGRAY); date.setGravity(Gravity.CENTER); l.addView(date);
  TextView name=new TextView(this); name.setText("Clock OS 2.0"); name.setTextSize(15);
  name.setTextColor(Color.GRAY); name.setGravity(Gravity.CENTER); name.setPadding(0,8,0,36); l.addView(name);
  EditText search=new EditText(this); search.setHint("Search apps"); search.setTextColor(Color.WHITE);
  search.setHintTextColor(Color.GRAY); search.setBackground(bg(Color.argb(80,255,255,255),60));
  search.setPadding(40,24,40,24); search.setSingleLine(true);
  search.addTextChangedListener(new TextWatcher(){
   public void beforeTextChanged(CharSequence a,int b,int c,int d){}
   public void onTextChanged(CharSequence a,int b,int c,int d){
    if(a.length()>0){ fillDrawer(a.toString()); fadeIn(drawer); } }
   public void afterTextChanged(Editable a){}
  });
  l.addView(search);
  GridLayout grid=new GridLayout(this); grid.setColumnCount(4); grid.setPadding(0,30,0,0);
  grid.addView(icon("N","Nova",v->openApp("NOVA Browser")));
  grid.addView(icon("◉","Nabdh",v->openApp("Nabdh")));
  grid.addView(icon("C","Store",v->Toast.makeText(this,"Clock Store  .fdod / .mdod",Toast.LENGTH_SHORT).show()));
  grid.addView(icon("⚙","Settings",v->openIntent(new Intent(Settings.ACTION_SETTINGS),"Settings")));
  grid.addView(icon("▦","All Apps",v->{ fillDrawer(""); fadeIn(drawer); }));
  grid.addView(icon("▣","Files",v->openApp("Files")));
  grid.addView(icon("◍","Gallery",v->openIntent(new Intent(Intent.ACTION_VIEW).setType("image/*"),"Gallery")));
  grid.addView(icon("⏻","Power",v->powerMenu()));
  l.addView(grid);
  LinearLayout dock=new LinearLayout(this); dock.setOrientation(LinearLayout.HORIZONTAL);
  dock.setBackground(bg(Color.argb(90,255,255,255),50)); dock.setPadding(16,16,16,16);
  LinearLayout.LayoutParams dp=new LinearLayout.LayoutParams(-1,-2); dp.setMargins(0,36,0,0); dock.setLayoutParams(dp);
  String[][] dockApps={{"☎","Phone"},{"N","Nova"},{"✉","Messages"},{"◍","Camera"}};
  for(String[] da:dockApps){
   Button b=new Button(this); b.setText(da[0]+"\n"+da[1]); b.setTextSize(12); b.setTextColor(Color.WHITE);
   b.setBackgroundColor(Color.TRANSPARENT); b.setAllCaps(false);
   b.setLayoutParams(new LinearLayout.LayoutParams(0,190,1f));
   b.setOnClickListener(v->{
    if(da[1].equals("Phone")) openIntent(new Intent(Intent.ACTION_DIAL),"Phone");
    else if(da[1].equals("Nova")) openApp("NOVA Browser");
    else if(da[1].equals("Messages")) openIntent(new Intent(Intent.ACTION_VIEW,Uri.parse("sms:")),"Messages");
    else openIntent(new Intent("android.media.action.IMAGE_CAPTURE"),"Camera");
   });
   dock.addView(b);
  }
  l.addView(dock);
  scroll.addView(l); root.addView(scroll);
  drawer=new LinearLayout(this); drawer.setOrientation(LinearLayout.VERTICAL);
  drawer.setBackgroundColor(Color.argb(245,12,8,24)); drawer.setPadding(30,50,30,30); drawer.setVisibility(View.GONE);
  TextView dt=new TextView(this); dt.setText("All Apps"); dt.setTextSize(26); dt.setTextColor(Color.WHITE); drawer.addView(dt);
  ScrollView ds=new ScrollView(this); drawerGrid=new GridLayout(this); drawerGrid.setColumnCount(4);
  ds.addView(drawerGrid); drawer.addView(ds);
  Button close=new Button(this); close.setText("Close"); close.setTextColor(Color.WHITE);
  close.setBackground(bg(Color.argb(90,255,255,255),40));
  close.setOnClickListener(v->fadeOut(drawer)); drawer.addView(close);
  root.addView(drawer,new FrameLayout.LayoutParams(-1,-1));
  lock=new LinearLayout(this); lock.setOrientation(LinearLayout.VERTICAL); lock.setGravity(Gravity.CENTER);
  lock.setBackground(wallpaper); lock.setVisibility(View.GONE);
  ImageView lockLogo=new ImageView(this); lockLogo.setImageResource(R.drawable.logo);
  lockLogo.setLayoutParams(new LinearLayout.LayoutParams(300,300)); lock.addView(lockLogo);
  TextClock lockClock=new TextClock(this); lockClock.setFormat24Hour("HH:mm"); lockClock.setFormat12Hour("h:mm");
  lockClock.setTextSize(84); lockClock.setTextColor(Color.WHITE); lockClock.setGravity(Gravity.CENTER); lock.addView(lockClock);
  TextView unlock=new TextView(this); unlock.setText("Tap to unlock"); unlock.setTextColor(Color.LTGRAY);
  unlock.setTextSize(17); unlock.setGravity(Gravity.CENTER); unlock.setPadding(0,40,0,0); lock.addView(unlock);
  lock.setOnClickListener(v->fadeOut(lock));
  root.addView(lock,new FrameLayout.LayoutParams(-1,-1));
  boot=new LinearLayout(this); boot.setOrientation(LinearLayout.VERTICAL); boot.setGravity(Gravity.CENTER);
  boot.setBackgroundColor(Color.BLACK); boot.setVisibility(View.GONE);
  ImageView logo=new ImageView(this); logo.setImageResource(R.drawable.logo);
  logo.setLayoutParams(new LinearLayout.LayoutParams(520,520)); boot.addView(logo);
  TextView bootName=new TextView(this); bootName.setText("Clock OS"); bootName.setTextSize(30);
  bootName.setTextColor(Color.WHITE); bootName.setGravity(Gravity.CENTER); boot.addView(bootName);
  root.addView(boot,new FrameLayout.LayoutParams(-1,-1));
  setContentView(root);
  showBoot();
 }
 public void onBackPressed(){ if(drawer.getVisibility()==View.VISIBLE) fadeOut(drawer); }
}
JAVA
BT=$ANDROID_HOME/build-tools/34.0.0
AJ=$ANDROID_HOME/platforms/android-34/android.jar
$BT/aapt2 compile --dir apk/res -o apk/res.zip
$BT/aapt2 link --version-code 4 --version-name 2.0 -o apk/unsigned.apk -I $AJ --manifest apk/AndroidManifest.xml apk/res.zip --java apk/gen
javac --release 8 -cp $AJ -d apk/classes $(find apk/gen apk/src -name "*.java")
$ANDROID_HOME/build-tools/30.0.3/d8 --min-api 26 --lib $AJ --output apk/dex $(find apk/classes -name "*.class")
cd apk/dex && zip -q ../unsigned.apk classes.dex && cd ../..
$BT/zipalign -f 4 apk/unsigned.apk apk/aligned.apk
keytool -genkeypair -keystore apk/key.jks -alias clock -keyalg RSA -keysize 2048 -validity 10000 -storepass clockos -keypass clockos -dname "CN=Clock OS" >/dev/null 2>&1
$BT/apksigner sign --v1-signing-enabled true --v2-signing-enabled true --v3-signing-enabled true --ks apk/key.jks --ks-pass pass:clockos --key-pass pass:clockos --out out/ClockOS.apk apk/aligned.apk
$BT/apksigner verify --verbose out/ClockOS.apk
$BT/aapt dump badging out/ClockOS.apk | head -3
ls -lh out
