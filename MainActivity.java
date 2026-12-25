package com.clockos.launcher;
import android.app.*; import android.content.*; import android.content.pm.*; import android.graphics.*; import android.graphics.drawable.*; import android.net.Uri; import android.os.*; import android.provider.Settings; import android.text.*; import android.view.*; import android.widget.*;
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
 ResolveInfo findApp(String name){
  for(ResolveInfo a:allApps()) if(a.loadLabel(getPackageManager()).toString().toLowerCase().contains(name.toLowerCase())) return a;
  return null;
 }
 void launch(ResolveInfo a){
  Intent i=new Intent(Intent.ACTION_MAIN); i.addCategory(Intent.CATEGORY_LAUNCHER);
  i.setComponent(new ComponentName(a.activityInfo.packageName,a.activityInfo.name));
  i.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK); startActivity(i);
 }
 void openApp(String name){
  ResolveInfo a=findApp(name); if(a!=null) launch(a);
  else Toast.makeText(this,name+" not found",Toast.LENGTH_SHORT).show();
 }
 void openIntent(Intent i,String name){ try{ i.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK); startActivity(i); }catch(Exception e){ Toast.makeText(this,name,Toast.LENGTH_SHORT).show(); } }
 LinearLayout cell(View.OnClickListener click){
  LinearLayout box=new LinearLayout(this); box.setOrientation(LinearLayout.VERTICAL); box.setGravity(Gravity.CENTER);
  GridLayout.LayoutParams p=new GridLayout.LayoutParams(); p.width=0; p.height=280;
  p.columnSpec=GridLayout.spec(GridLayout.UNDEFINED,1f); p.setMargins(8,14,8,14); box.setLayoutParams(p);
  box.setOnClickListener(click); return box;
 }
 TextView label(String s){
  TextView t=new TextView(this); t.setText(s); t.setTextSize(14); t.setTextColor(Color.WHITE);
  t.setGravity(Gravity.CENTER); t.setMaxLines(1); t.setEllipsize(TextUtils.TruncateAt.END);
  t.setShadowLayer(6,0,2,Color.BLACK); t.setPadding(4,14,4,0); return t;
 }
 LinearLayout appCell(ResolveInfo a){
  LinearLayout box=cell(v->launch(a));
  ImageView img=new ImageView(this); img.setImageDrawable(a.loadIcon(getPackageManager()));
  img.setLayoutParams(new LinearLayout.LayoutParams(150,150)); box.addView(img);
  box.addView(label(a.loadLabel(getPackageManager()).toString())); return box;
 }
 LinearLayout realIcon(String search,String name,View.OnClickListener click){
  LinearLayout box=cell(click); ResolveInfo a=findApp(search);
  ImageView img=new ImageView(this);
  if(a!=null) img.setImageDrawable(a.loadIcon(getPackageManager()));
  img.setLayoutParams(new LinearLayout.LayoutParams(150,150)); box.addView(img);
  box.addView(label(name)); return box;
 }
 LinearLayout customIcon(String symbol,String name,int color,View.OnClickListener click){
  LinearLayout box=cell(click);
  TextView icon=new TextView(this); icon.setText(symbol); icon.setTextSize(44);
  icon.setTextColor(Color.WHITE); icon.setGravity(Gravity.CENTER); icon.setBackground(bg(color,42));
  icon.setLayoutParams(new LinearLayout.LayoutParams(150,150)); box.addView(icon);
  box.addView(label(name)); return box;
 }
 void fillDrawer(String filter){
  drawerGrid.removeAllViews();
  for(ResolveInfo a:allApps()){
   String name=a.loadLabel(getPackageManager()).toString();
   if(!filter.isEmpty() && !name.toLowerCase().contains(filter.toLowerCase())) continue;
   LinearLayout box=cell(v->{ drawer.setVisibility(View.GONE); launch(a); });
   ImageView img=new ImageView(this); img.setImageDrawable(a.loadIcon(getPackageManager()));
   img.setLayoutParams(new LinearLayout.LayoutParams(150,150)); box.addView(img);
   box.addView(label(name)); drawerGrid.addView(box);
  }
 }
 void powerMenu(){
  new AlertDialog.Builder(this).setTitle("Clock OS")
   .setItems(new String[]{"Restart","Lock","Cancel"},(d,w)->{
    if(w==0) showBoot(); else if(w==1) fadeIn(lock);
   }).show();
 }
 LinearLayout dockIcon(String search,String symbol,int color,View.OnClickListener click){
  LinearLayout box=new LinearLayout(this); box.setOrientation(LinearLayout.VERTICAL); box.setGravity(Gravity.CENTER);
  box.setLayoutParams(new LinearLayout.LayoutParams(0,170,1f)); box.setOnClickListener(click);
  ResolveInfo a=search==null?null:findApp(search);
  if(a!=null){
   ImageView img=new ImageView(this); img.setImageDrawable(a.loadIcon(getPackageManager()));
   img.setLayoutParams(new LinearLayout.LayoutParams(140,140)); box.addView(img);
  } else {
   TextView icon=new TextView(this); icon.setText(symbol); icon.setTextSize(40);
   icon.setTextColor(Color.WHITE); icon.setGravity(Gravity.CENTER); icon.setBackground(bg(color,40));
   icon.setLayoutParams(new LinearLayout.LayoutParams(140,140)); box.addView(icon);
  }
  return box;
 }
 protected void onCreate(Bundle s){ super.onCreate(s);
  root=new FrameLayout(this);
  GradientDrawable wallpaper=new GradientDrawable(GradientDrawable.Orientation.TOP_BOTTOM,
   new int[]{Color.rgb(52,24,84),Color.rgb(18,12,40),Color.BLACK});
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
  clock.setTextSize(96); clock.setTextColor(Color.WHITE); clock.setGravity(Gravity.CENTER);
  clock.setShadowLayer(10,0,4,Color.BLACK); clock.setPadding(0,44,0,0); l.addView(clock);
  TextClock date=new TextClock(this); date.setFormat24Hour("EEEE, d MMMM"); date.setFormat12Hour("EEEE, d MMMM");
  date.setTextSize(19); date.setTextColor(Color.rgb(220,205,255)); date.setGravity(Gravity.CENTER); l.addView(date);
  TextView name=new TextView(this); name.setText("Clock OS 2.0"); name.setTextSize(15);
  name.setTextColor(Color.LTGRAY); name.setGravity(Gravity.CENTER); name.setPadding(0,8,0,30); l.addView(name);
  EditText search=new EditText(this); search.setHint("Search apps"); search.setTextColor(Color.WHITE);
  search.setHintTextColor(Color.LTGRAY); search.setBackground(bg(Color.argb(70,0,0,0),60));
  search.setPadding(40,24,40,24); search.setSingleLine(true);
  search.addTextChangedListener(new TextWatcher(){
   public void beforeTextChanged(CharSequence a,int b,int c,int d){}
   public void onTextChanged(CharSequence a,int b,int c,int d){
    if(a.length()>0){ fillDrawer(a.toString()); fadeIn(drawer); } }
   public void afterTextChanged(Editable a){}
  });
  l.addView(search);
  GridLayout grid=new GridLayout(this); grid.setColumnCount(4); grid.setPadding(0,26,0,0);
  grid.addView(realIcon("NOVA Browser","Nova",v->openApp("NOVA Browser")));
  grid.addView(customIcon("◉","Nabdh",Color.rgb(0,170,120),v->openApp("Nabdh")));
  grid.addView(customIcon("C","Store",Color.rgb(150,90,220),v->Toast.makeText(this,"Clock Store  .fdod / .mdod",Toast.LENGTH_SHORT).show()));
  grid.addView(customIcon("⏻","Power",Color.rgb(210,60,60),v->powerMenu()));
  String[] skip={"nova","clock os","phone","messages","camera"};
  int shown=0;
  for(ResolveInfo a:allApps()){
   if(shown>=16) break;
   String appName=a.loadLabel(getPackageManager()).toString().toLowerCase();
   boolean bad=false;
   for(String s2:skip) if(appName.contains(s2)) bad=true;
   if(bad) continue;
   grid.addView(appCell(a)); shown++;
  }
  grid.addView(customIcon("▦","All Apps",Color.rgb(220,140,0),v->{ fillDrawer(""); fadeIn(drawer); }));
  l.addView(grid);
  LinearLayout dock=new LinearLayout(this); dock.setOrientation(LinearLayout.HORIZONTAL);
  dock.setBackground(bg(Color.argb(110,40,40,50),56)); dock.setPadding(18,18,18,18);
  LinearLayout.LayoutParams dp=new LinearLayout.LayoutParams(-1,-2); dp.setMargins(0,34,0,0); dock.setLayoutParams(dp);
  dock.addView(dockIcon("Phone","☎",Color.rgb(0,180,90),v->openIntent(new Intent(Intent.ACTION_DIAL),"Phone")));
  dock.addView(dockIcon("NOVA Browser","N",Color.rgb(0,150,200),v->openApp("NOVA Browser")));
  dock.addView(dockIcon("Messages","✉",Color.rgb(70,120,240),v->openIntent(new Intent(Intent.ACTION_VIEW,Uri.parse("sms:")),"Messages")));
  dock.addView(dockIcon("Camera","◍",Color.rgb(120,120,140),v->openIntent(new Intent("android.media.action.IMAGE_CAPTURE"),"Camera")));
  l.addView(dock);
  scroll.addView(l); root.addView(scroll);
  drawer=new LinearLayout(this); drawer.setOrientation(LinearLayout.VERTICAL);
  drawer.setBackgroundColor(Color.argb(248,16,12,34)); drawer.setPadding(30,50,30,30); drawer.setVisibility(View.GONE);
  TextView dt=new TextView(this); dt.setText("All Apps"); dt.setTextSize(26); dt.setTextColor(Color.WHITE); drawer.addView(dt);
  ScrollView ds=new ScrollView(this); drawerGrid=new GridLayout(this); drawerGrid.setColumnCount(4);
  ds.addView(drawerGrid); drawer.addView(ds);
  Button close=new Button(this); close.setText("Close"); close.setTextColor(Color.WHITE);
  close.setBackground(bg(Color.argb(80,255,255,255),40)); close.setBackgroundTintList(null);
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
