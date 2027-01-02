#!/bin/bash
set -x
sudo apt-get update
sudo apt-get install -y p7zip-full squashfs-tools xorriso imagemagick zip unzip curl python3 file erofs-utils e2fsprogs aapt apksigner default-jdk-headless
ls -lh ..
mkdir -p work out
cd work
curl -L --fail -o bliss.iso "https://sourceforge.net/projects/blissos-x86/files/Official/BlissOS16/FOSS/Generic/Bliss-v16.9.7-x86_64-OFFICIAL-foss-20241011.iso/download"
ls -lh bliss.iso
SIZE=$(stat -c%s bliss.iso)
if [ "$SIZE" -lt 1200000000 ]; then echo "BASE TOO SMALL $SIZE"; exit 1; fi
mkdir -p iso && 7z x -y bliss.iso -oiso >/dev/null
ls -lh iso

LOGO=""; OWNER=""
for f in ../*.png ../*.jpg ../*.jpeg ../*.webp; do
  [ -f "$f" ] || continue
  case "$f" in *wallpaper*) continue;; esac
  W=$(identify -format "%w" "$f" 2>/dev/null || echo 0)
  H=$(identify -format "%h" "$f" 2>/dev/null || echo 0)
  echo "$f ${W}x${H}"
  [ "$W" -gt 0 ] || continue
  if [ "$W" -gt $((H*13/10)) ]; then OWNER="$f"; else LOGO="$f"; fi
done
echo "LOGO=$LOGO OWNER=$OWNER"
WALL=""
[ -f ../wallpaper.png ] && WALL=../wallpaper.png
[ -z "$WALL" ] && WALL="$OWNER"
echo "WALLPAPER FILE=$WALL"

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
  sudo sed -i 's/Bliss OS/Clock OS/g; s/BlissOS/Clock OS/g; s/Bliss/Clock OS/g' "$p" || true
  sudo sed -i 's/^ro.build.display.id=.*/ro.build.display.id=ClockOS-1.0/' "$p" || true
  sudo sed -i 's/^ro.modversion=.*/ro.modversion=ClockOS-1.0/' "$p" || true
  echo "ro.clockos.owner=Abdulrahman Ibrahim" | sudo tee -a "$p" >/dev/null
  echo "ro.clockos.made=Made in Iraq" | sudo tee -a "$p" >/dev/null
  echo "ro.setupwizard.mode=DISABLED" | sudo tee -a "$p" >/dev/null
done

for g in GmsCore PrebuiltGmsCore GoogleServicesFramework Phonesky GoogleLoginService ConfigUpdater GoogleBackupTransport; do
  sudo rm -rf "$S/priv-app/$g" "$S/app/$g" "$S/product/priv-app/$g" "$S/product/app/$g" "$S/system_ext/priv-app/$g" "$S/system_ext/app/$g"
  echo "removed $g"
done
sudo rm -f "$S/product/overlay/BlissConfigOverlay.apk" "$S/product/overlay/GmsOverlay.apk" "$S/product/overlay/GmsSettingsOverlay.apk"
sudo find "$S" -maxdepth 4 -iname "*blissify*" -print
sudo find "$S" -maxdepth 4 -iname "*blissify*" -exec rm -rf {} + 2>/dev/null || true
sudo find "$S" -maxdepth 4 \( -iname "*setupwizard*" -o -iname "*bliss*" -o -iname "*gms*" \) | head -30

addapp() {
  src=$(ls $1 2>/dev/null | head -1)
  if [ -n "$src" ]; then
    echo "app $2 $src"
    sudo mkdir -p "$S/app/$2"
    sudo cp "$src" "$S/app/$2/$2.apk"
    sudo chmod 644 "$S/app/$2/$2.apk"
  else
    echo "MISSING APP $2 $1"
  fi
}
addapp "../F-Droid.apk" F-Droid
addapp "../uptodown*.apk" WinTop
addapp "../app-release*.apk" Nova
addapp "../*15*.apk" Moraslti

mkdir -p search/res/layout search/res/drawable search/res/xml search/src/com/clockos/search search/gen
cat > search/AndroidManifest.xml <<'EOF'
<manifest xmlns:android="http://schemas.android.com/apk/res/android" package="com.clockos.search" android:versionCode="1" android:versionName="1.0">
  <uses-sdk android:minSdkVersion="21" android:targetSdkVersion="33"/>
  <application android:label="Clock Search" android:theme="@android:style/Theme.Material.Light.NoActionBar">
    <activity android:name=".MainActivity" android:exported="true">
      <intent-filter>
        <action android:name="android.intent.action.MAIN"/>
        <category android:name="android.intent.category.LAUNCHER"/>
      </intent-filter>
    </activity>
    <receiver android:name=".SearchWidget" android:exported="true">
      <intent-filter>
        <action android:name="android.appwidget.action.APPWIDGET_UPDATE"/>
      </intent-filter>
      <meta-data android:name="android.appwidget.provider" android:resource="@xml/widget_info"/>
    </receiver>
  </application>
</manifest>
EOF
cat > search/res/layout/widget.xml <<'EOF'
<LinearLayout xmlns:android="http://schemas.android.com/apk/res/android" android:id="@+id/bar" android:layout_width="match_parent" android:layout_height="match_parent" android:orientation="horizontal" android:gravity="center_vertical" android:padding="14dp" android:background="@drawable/bar_bg">
  <TextView android:layout_width="wrap_content" android:layout_height="wrap_content" android:text="🔍" android:textSize="18sp"/>
  <TextView android:layout_width="wrap_content" android:layout_height="wrap_content" android:text="ابحث في Clock OS" android:textSize="16sp" android:layout_marginLeft="10dp"/>
</LinearLayout>
EOF
cat > search/res/drawable/bar_bg.xml <<'EOF'
<shape xmlns:android="http://schemas.android.com/apk/res/android" android:shape="rectangle">
  <corners android:radius="28dp"/>
  <solid android:color="#FFFFFFFF"/>
</shape>
EOF
cat > search/res/xml/widget_info.xml <<'EOF'
<appwidget-provider xmlns:android="http://schemas.android.com/apk/res/android" android:minWidth="250dp" android:minHeight="56dp" android:initialLayout="@layout/widget" android:resizeMode="horizontal"/>
EOF
cat > search/src/com/clockos/search/MainActivity.java <<'EOF'
package com.clockos.search;
import android.app.Activity;
import android.content.Intent;
import android.net.Uri;
import android.os.Bundle;
import android.view.Gravity;
import android.view.inputmethod.EditorInfo;
import android.widget.EditText;
import android.widget.LinearLayout;
import java.net.URLEncoder;
public class MainActivity extends Activity {
  protected void onCreate(Bundle b) {
    super.onCreate(b);
    LinearLayout root = new LinearLayout(this);
    root.setOrientation(LinearLayout.VERTICAL);
    root.setGravity(Gravity.TOP);
    root.setPadding(40, 60, 40, 40);
    final EditText box = new EditText(this);
    box.setHint("ابحث في Clock OS");
    box.setSingleLine(true);
    box.setImeOptions(EditorInfo.IME_ACTION_SEARCH);
    box.setOnEditorActionListener((v, actionId, event) -> {
      try {
        String q = URLEncoder.encode(box.getText().toString(), "UTF-8");
        startActivity(new Intent(Intent.ACTION_VIEW, Uri.parse("https://www.bing.com/search?q=" + q)));
        finish();
      } catch (Exception e) {}
      return true;
    });
    root.addView(box);
    setContentView(root);
    box.requestFocus();
  }
}
EOF
cat > search/src/com/clockos/search/SearchWidget.java <<'EOF'
package com.clockos.search;
import android.app.PendingIntent;
import android.appwidget.AppWidgetManager;
import android.appwidget.AppWidgetProvider;
import android.content.Context;
import android.content.Intent;
import android.widget.RemoteViews;
public class SearchWidget extends AppWidgetProvider {
  public void onUpdate(Context c, AppWidgetManager m, int[] ids) {
    for (int id : ids) {
      RemoteViews v = new RemoteViews(c.getPackageName(), R.layout.widget);
      Intent i = new Intent(c, MainActivity.class);
      PendingIntent p = PendingIntent.getActivity(c, 0, i, PendingIntent.FLAG_UPDATE_CURRENT);
      v.setOnClickPendingIntent(R.id.bar, p);
      m.updateAppWidget(id, v);
    }
  }
}
EOF
AJAR=$(ls /usr/lib/android-sdk/platforms/*/android.jar 2>/dev/null | head -1)
echo "android.jar=$AJAR"
aapt package -f -M search/AndroidManifest.xml -S search/res -I "$AJAR" -J search/gen -F search-unsigned.apk
javac -cp "$AJAR" -d search/classes $(find search/src search/gen -name "*.java")
curl -L -o r8.jar "https://storage.googleapis.com/r8-releases/raw/8.5.35/r8.jar"
java -cp r8.jar com.android.tools.r8.D8 --output search/classes.dex --lib "$AJAR" $(find search -name "*.class")
ls -lh search/classes.dex
zip -j search-unsigned.apk search/classes.dex
keytool -genkeypair -keystore debug.keystore -storepass android -keypass android -alias androiddebugkey -keyalg RSA -keysize 2048 -validity 10000 -dname "CN=ClockOS" || true
zipalign -f 4 search-unsigned.apk search-aligned.apk
apksigner sign --ks debug.keystore --ks-pass pass:android --key-pass pass:android --out ClockSearch.apk search-aligned.apk
ls -lh ClockSearch.apk
sudo mkdir -p "$S/app/ClockSearch"
sudo cp ClockSearch.apk "$S/app/ClockSearch/ClockSearch.apk"
sudo chmod 644 "$S/app/ClockSearch/ClockSearch.apk"

mkdir -p settings/res/drawable settings/src/com/clockos/settings settings/gen
if [ -n "$LOGO" ]; then
  convert "$LOGO" -resize 192x192 -background none -gravity center -extent 192x192 settings/res/drawable/ic_launcher.png
else
  convert -size 192x192 xc:black -fill white -gravity center -pointsize 60 -annotate 0 "C" settings/res/drawable/ic_launcher.png
fi
cat > settings/AndroidManifest.xml <<'EOF'
<manifest xmlns:android="http://schemas.android.com/apk/res/android" package="com.clockos.settings" android:versionCode="1" android:versionName="1.0">
  <uses-sdk android:minSdkVersion="21" android:targetSdkVersion="33"/>
  <application android:label="إعدادات Clock OS" android:icon="@drawable/ic_launcher" android:theme="@android:style/Theme.Material.Light.NoActionBar">
    <activity android:name=".MainActivity" android:exported="true">
      <intent-filter>
        <action android:name="android.intent.action.MAIN"/>
        <category android:name="android.intent.category.LAUNCHER"/>
      </intent-filter>
    </activity>
  </application>
</manifest>
EOF
cat > settings/src/com/clockos/settings/MainActivity.java <<'EOF'
package com.clockos.settings;
import android.app.Activity;
import android.content.Intent;
import android.os.Bundle;
import android.provider.Settings;
import android.view.View;
import android.widget.Button;
import android.widget.LinearLayout;
import android.widget.ScrollView;
import android.widget.TextView;
public class MainActivity extends Activity {
  void add(LinearLayout root, String label, final String action) {
    Button b = new Button(this);
    b.setText(label);
    b.setTextSize(18);
    b.setAllCaps(false);
    b.setOnClickListener(new View.OnClickListener() {
      public void onClick(View v) {
        try { startActivity(new Intent(action)); } catch (Exception e) {
          try { startActivity(new Intent(Settings.ACTION_SETTINGS)); } catch (Exception e2) {}
        }
      }
    });
    root.addView(b);
  }
  protected void onCreate(Bundle b) {
    super.onCreate(b);
    ScrollView scroll = new ScrollView(this);
    LinearLayout root = new LinearLayout(this);
    root.setOrientation(LinearLayout.VERTICAL);
    root.setPadding(40, 50, 40, 40);
    TextView title = new TextView(this);
    title.setText("إعدادات Clock OS");
    title.setTextSize(28);
    root.addView(title);
    TextView sub = new TextView(this);
    sub.setText("Made in Iraq - عبدالرحمن ابراهيم");
    sub.setTextSize(15);
    root.addView(sub);
    add(root, "الشبكة والإنترنت", Settings.ACTION_WIFI_SETTINGS);
    add(root, "بلوتوث", Settings.ACTION_BLUETOOTH_SETTINGS);
    add(root, "الشاشة والسطوع", Settings.ACTION_DISPLAY_SETTINGS);
    add(root, "الصوت", Settings.ACTION_SOUND_SETTINGS);
    add(root, "التطبيقات", Settings.ACTION_APPLICATION_SETTINGS);
    add(root, "البطارية", Settings.ACTION_BATTERY_SAVER_SETTINGS);
    add(root, "التخزين", Settings.ACTION_INTERNAL_STORAGE_SETTINGS);
    add(root, "اللغة والإدخال", Settings.ACTION_INPUT_METHOD_SETTINGS);
    add(root, "التاريخ والوقت", Settings.ACTION_DATE_SETTINGS);
    add(root, "الأمان", Settings.ACTION_SECURITY_SETTINGS);
    add(root, "حول Clock OS", Settings.ACTION_DEVICE_INFO_SETTINGS);
    add(root, "كل الإعدادات", Settings.ACTION_SETTINGS);
    scroll.addView(root);
    setContentView(scroll);
  }
}
EOF
aapt package -f -M settings/AndroidManifest.xml -S settings/res -I "$AJAR" -J settings/gen -F settings-unsigned.apk
javac -cp "$AJAR" -d settings/classes $(find settings/src settings/gen -name "*.java")
java -cp r8.jar com.android.tools.r8.D8 --output settings/classes.dex --lib "$AJAR" $(find settings -name "*.class")
zip -j settings-unsigned.apk settings/classes.dex
zipalign -f 4 settings-unsigned.apk settings-aligned.apk
apksigner sign --ks debug.keystore --ks-pass pass:android --key-pass pass:android --out ClockSettings.apk settings-aligned.apk
ls -lh ClockSettings.apk
sudo mkdir -p "$S/app/ClockSettings"
sudo cp ClockSettings.apk "$S/app/ClockSettings/ClockSettings.apk"
sudo chmod 644 "$S/app/ClockSettings/ClockSettings.apk"

mkdir -p partner/res/xml partner/res/values
cat > partner/res/values/attrs.xml <<'EOF'
<resources>
  <attr name="packageName" format="string"/>
  <attr name="className" format="string"/>
  <attr name="screen" format="integer"/>
  <attr name="x" format="integer"/>
  <attr name="y" format="integer"/>
  <attr name="spanX" format="integer"/>
  <attr name="spanY" format="integer"/>
</resources>
EOF
X=0
{
  echo '<favorites xmlns:launcher="http://schemas.android.com/apk/res-auto/com.android.launcher3">'
  for apk in ../F-Droid.apk ../uptodown*.apk ../app-release*.apk ../*15*.apk; do
    [ -f "$apk" ] || continue
    PKG=$(aapt dump badging "$apk" 2>/dev/null | sed -n "s/^package: name='\([^']*\)'.*/\1/p")
    ACT=$(aapt dump badging "$apk" 2>/dev/null | sed -n "s/^launchable-activity: name='\([^']*\)'.*/\1/p")
    echo "desktop $apk $PKG $ACT" >&2
    if [ -n "$PKG" ] && [ -n "$ACT" ]; then
      echo "  <favorite launcher:packageName=\"$PKG\" launcher:className=\"$ACT\" launcher:screen=\"0\" launcher:x=\"$X\" launcher:y=\"1\"/>"
      X=$((X+1))
    fi
  done
  echo "  <favorite launcher:packageName=\"com.clockos.settings\" launcher:className=\"com.clockos.settings.MainActivity\" launcher:screen=\"0\" launcher:x=\"$X\" launcher:y=\"1\"/>"
  echo '  <appwidget launcher:packageName="com.clockos.search" launcher:className="com.clockos.search.SearchWidget" launcher:screen="0" launcher:x="0" launcher:y="0" launcher:spanX="4" launcher:spanY="1"/>'
  echo '</favorites>'
} > partner/res/xml/default_layout.xml
cat partner/res/xml/default_layout.xml
cat > partner/AndroidManifest.xml <<'EOF'
<manifest xmlns:android="http://schemas.android.com/apk/res/android" package="com.android.partnerbrowsercustomizations">
  <uses-sdk android:minSdkVersion="21" android:targetSdkVersion="33"/>
  <application android:label="ClockOS Partner" android:hasCode="false"/>
</manifest>
EOF
aapt package -f -M partner/AndroidManifest.xml -S partner/res -I "$AJAR" -F partner-unsigned.apk
ls -lh partner-unsigned.apk
zipalign -f 4 partner-unsigned.apk partner-aligned.apk
apksigner sign --ks debug.keystore --ks-pass pass:android --key-pass pass:android --out partner.apk partner-aligned.apk
ls -lh partner.apk
sudo mkdir -p "$S/app/ClockOSPartner"
sudo cp partner.apk "$S/app/ClockOSPartner/ClockOSPartner.apk"
sudo chmod 644 "$S/app/ClockOSPartner/ClockOSPartner.apk"

if [ -n "$WALL" ]; then
  convert "$WALL" -resize 1920x1080^ -gravity center -extent 1920x1080 default_wallpaper.png
  sudo mkdir -p "$S/media"
  sudo cp default_wallpaper.png "$S/media/wallpaper.png"
  mkdir -p overlay/res/drawable-nodpi
  cp default_wallpaper.png overlay/res/drawable-nodpi/default_wallpaper.png
  cat > overlay/AndroidManifest.xml <<'EOF'
<manifest xmlns:android="http://schemas.android.com/apk/res/android" package="com.clockos.wallpaper.overlay">
  <uses-sdk android:minSdkVersion="21" android:targetSdkVersion="33"/>
  <overlay android:targetPackage="android" android:isStatic="true" android:priority="999"/>
  <application android:label="ClockOS Wallpaper" android:hasCode="false"/>
</manifest>
EOF
  aapt package -f -M overlay/AndroidManifest.xml -S overlay/res -I "$AJAR" -F overlay-unsigned.apk
  zipalign -f 4 overlay-unsigned.apk overlay-aligned.apk
  apksigner sign --ks debug.keystore --ks-pass pass:android --key-pass pass:android --out ClockWallpaperOverlay.apk overlay-aligned.apk
  ls -lh ClockWallpaperOverlay.apk
  sudo mkdir -p "$S/product/overlay"
  sudo cp ClockWallpaperOverlay.apk "$S/product/overlay/ClockWallpaperOverlay.apk"
  sudo chmod 644 "$S/product/overlay/ClockWallpaperOverlay.apk"
  echo "WALLPAPER OVERLAY INSTALLED"
fi

mkdir -p bootanim/part0 bootanim/part1
if [ -n "$LOGO" ]; then
  convert "$LOGO" -resize 900x900 -background black -gravity center -extent 1080x1920 bootanim/part0/frame.png
else
  convert -size 1080x1920 xc:black -fill white -gravity center -pointsize 120 -annotate 0 "Clock OS" bootanim/part0/frame.png
fi
for i in $(seq -w 1 30); do cp bootanim/part0/frame.png bootanim/part0/frame$i.png; done
rm -f bootanim/part0/frame.png
if [ -n "$OWNER" ]; then
  convert "$OWNER" -resize 1080x1920 -background black -gravity center -extent 1080x1920 bootanim/part1/frame.png
else
  convert -size 1080x1920 xc:black -fill white -gravity center -pointsize 80 -annotate 0 "Made in Iraq" bootanim/part1/frame.png
fi
for i in $(seq -w 1 30); do cp bootanim/part1/frame.png bootanim/part1/frame$i.png; done
rm -f bootanim/part1/frame.png
printf "1080 1920 10\np 1 0 part0\np 0 0 part1\n" > bootanim/desc.txt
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
if [ "$OUTSIZE" -lt 1200000000 ]; then echo "OUTPUT TOO SMALL $OUTSIZE"; exit 1; fi
echo "DONE ClockOS.iso $OUTSIZE"
