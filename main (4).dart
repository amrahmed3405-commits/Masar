import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting('ar');
  final data = MasarData();
  await data.load();
  runApp(MasarApp(data: data));
}

const navy = Color(0xFF101B33);
const navy2 = Color(0xFF1B2B4B);
const mint = Color(0xFF56D6B0);
const gold = Color(0xFFE7B85C);
const muted = Color(0xFF8792A8);
const periods = ['بعد الفجر', 'الصباح', 'بعد الظهر', 'بعد العصر', 'بعد المغرب', 'بعد العشاء'];
const periodIcons = [Icons.wb_twilight, Icons.wb_sunny_outlined, Icons.light_mode_outlined,
  Icons.wb_cloudy_outlined, Icons.nights_stay_outlined, Icons.dark_mode_outlined];

class MasarTask {
  String id, title, note, period, pathId;
  int minutes;
  DateTime date;
  bool done;
  MasarTask({required this.id, required this.title, this.note = '', required this.period,
    required this.minutes, required this.date, this.done = false, this.pathId = ''});
  Map<String, dynamic> toJson() => {'id':id,'title':title,'note':note,'period':period,
    'minutes':minutes,'date':date.toIso8601String(),'done':done,'pathId':pathId};
  factory MasarTask.fromJson(Map<String,dynamic> j) => MasarTask(
    id:j['id'] ?? UniqueKey().toString(), title:j['title'] ?? '', note:j['note'] ?? '',
    period:j['period'] ?? periods.first, minutes:j['minutes'] ?? 30,
    date:DateTime.tryParse(j['date'] ?? '') ?? DateTime.now(), done:j['done'] ?? false,
    pathId:j['pathId'] ?? '');
}

class MasarPath {
  String id, title, category;
  int dailyMinutes;
  Color color;
  MasarPath({required this.id, required this.title, this.category='شخصي', this.dailyMinutes=60, this.color=mint});
  Map<String,dynamic> toJson()=>{'id':id,'title':title,'category':category,'dailyMinutes':dailyMinutes,'color':color.value};
  factory MasarPath.fromJson(Map<String,dynamic> j)=>MasarPath(id:j['id']??'',title:j['title']??'',
    category:j['category']??'شخصي',dailyMinutes:j['dailyMinutes']??60,color:Color(j['color']??mint.value));
}

class MasarData extends ChangeNotifier {
  final tasks=<MasarTask>[]; final paths=<MasarPath>[];
  bool dark=true; int tab=0; DateTime selected=DateUtils.dateOnly(DateTime.now());
  Future<void> load() async {
    final p=await SharedPreferences.getInstance(); dark=p.getBool('dark')??true;
    try { tasks.addAll((jsonDecode(p.getString('tasks')??'[]') as List).map((e)=>MasarTask.fromJson(e))); } catch (_) {}
    try { paths.addAll((jsonDecode(p.getString('paths')??'[]') as List).map((e)=>MasarPath.fromJson(e))); } catch (_) {}
    if(paths.isEmpty){ paths.addAll([MasarPath(id:'study',title:'الدراسة والتعلم',category:'تعلم',dailyMinutes:90),
      MasarPath(id:'quran',title:'القرآن الكريم',category:'عبادة',dailyMinutes:45,color:gold)]); await save(); }
  }
  Future<void> save() async { final p=await SharedPreferences.getInstance();
    await p.setBool('dark',dark); await p.setString('tasks',jsonEncode(tasks.map((e)=>e.toJson()).toList()));
    await p.setString('paths',jsonEncode(paths.map((e)=>e.toJson()).toList())); }
  List<MasarTask> onDay(DateTime d){final x=tasks.where((t)=>DateUtils.isSameDay(t.date,d)).toList();
    x.sort((a,b)=>periods.indexOf(a.period).compareTo(periods.indexOf(b.period))); return x;}
  void refresh() { save(); notifyListeners(); }
  void addTask(MasarTask t){tasks.add(t);refresh();}
  void addPath(MasarPath p){paths.add(p);refresh();}
  void toggle(MasarTask t){t.done=!t.done;refresh();}
  void tomorrow(MasarTask t){t.date=DateUtils.dateOnly(t.date.add(const Duration(days:1)));refresh();}
  void removeTask(MasarTask t){tasks.remove(t);refresh();}
  void removePath(MasarPath p){paths.remove(p);for(final t in tasks){if(t.pathId==p.id)t.pathId='';}refresh();}
  void setTab(int i){tab=i;notifyListeners();}
  void setDay(DateTime d){selected=DateUtils.dateOnly(d);notifyListeners();}
  void theme(){dark=!dark;refresh();}
}

class MasarApp extends StatelessWidget {
  final MasarData data; const MasarApp({super.key,required this.data});
  @override Widget build(BuildContext context)=>ListenableBuilder(listenable:data,builder:(context,_) => MaterialApp(
    debugShowCheckedModeBanner:false,title:'مَسار',themeMode:data.dark?ThemeMode.dark:ThemeMode.light,
    theme:ThemeData(useMaterial3:true,brightness:Brightness.light,scaffoldBackgroundColor:const Color(0xFFF4F6FA),
      colorScheme:ColorScheme.fromSeed(seedColor:navy,brightness:Brightness.light)),
    darkTheme:ThemeData(useMaterial3:true,brightness:Brightness.dark,scaffoldBackgroundColor:navy,
      colorScheme:ColorScheme.fromSeed(seedColor:mint,brightness:Brightness.dark,primary:mint,secondary:gold,surface:navy2)),
    home:Directionality(textDirection:TextDirection.rtl,child:MasarShell(data:data)))));
}

class MasarShell extends StatelessWidget {
  final MasarData data; const MasarShell({super.key,required this.data});
  @override Widget build(BuildContext context){
    final pages=[TodayPage(data:data),PathsPage(data:data),WeekPage(data:data),StatsPage(data:data),SettingsPage(data:data)];
    return Scaffold(body:SafeArea(child:pages[data.tab]),
      floatingActionButton:data.tab<2?FloatingActionButton(backgroundColor:mint,foregroundColor:navy,
        onPressed:()=>data.tab==0?taskDialog(context,data):pathDialog(context,data),child:const Icon(Icons.add_rounded,size:28)):null,
      bottomNavigationBar:NavigationBar(selectedIndex:data.tab,onDestinationSelected:data.setTab,
        backgroundColor:data.dark?navy2:Colors.white,indicatorColor:mint.withOpacity(.2),destinations:const [
          NavigationDestination(icon:Icon(Icons.today_outlined),selectedIcon:Icon(Icons.today),label:'اليوم'),
          NavigationDestination(icon:Icon(Icons.route_outlined),selectedIcon:Icon(Icons.route),label:'مسارات'),
          NavigationDestination(icon:Icon(Icons.calendar_month_outlined),selectedIcon:Icon(Icons.calendar_month),label:'الأسبوع'),
          NavigationDestination(icon:Icon(Icons.insights_outlined),selectedIcon:Icon(Icons.insights),label:'إنجازي'),
          NavigationDestination(icon:Icon(Icons.tune),selectedIcon:Icon(Icons.tune),label:'الإعدادات') ]));
  }
}

class TodayPage extends StatelessWidget {
  final MasarData data; const TodayPage({super.key,required this.data});
  @override Widget build(BuildContext context){
    final tasks=data.onDay(data.selected),done=tasks.where((t)=>t.done).length,total=tasks.length;
    final today=DateUtils.isSameDay(data.selected,DateTime.now()); final pct=total==0?0.0:done/total;
    return ListView(padding:const EdgeInsets.fromLTRB(20,18,20,100),children:[
      Row(children:[Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
        Text(today?'أهلاً بيوم جديد 👋':'خطة اليوم',style:const TextStyle(color:muted,fontSize:13)),
        const SizedBox(height:3),const Text('مَسار',style:TextStyle(fontSize:30,fontWeight:FontWeight.w900)),
        Text(DateFormat('EEEE، d MMMM','ar').format(data.selected),style:const TextStyle(color:muted,fontSize:12))])),
        IconButton(onPressed:data.theme,icon:Icon(data.dark?Icons.light_mode:Icons.dark_mode))]),
      const SizedBox(height:16),const PrayerCard(),const SizedBox(height:15),
      Container(padding:const EdgeInsets.all(18),decoration:BoxDecoration(gradient:const LinearGradient(colors:[navy2,Color(0xFF2B4268)]),borderRadius:BorderRadius.circular(23)),
        child:Column(children:[Row(children:[const Expanded(child:Text('إنجازك اليوم',style:TextStyle(color:Colors.white,fontWeight:FontWeight.bold,fontSize:17))),
          Text('$done / $total مهام',style:const TextStyle(color:mint,fontWeight:FontWeight.bold))]),const SizedBox(height:12),
          ClipRRect(borderRadius:BorderRadius.circular(10),child:LinearProgressIndicator(value:pct,minHeight:9,backgroundColor:Colors.white24,color:mint)),
          const SizedBox(height:8),Row(children:[Text('${(pct*100).round()}% مكتمل',style:const TextStyle(color:Colors.white70,fontSize:12)),
            const Spacer(),Text(total==0?'ابدأ بإضافة أول مهمة':'استمر، أنت بتتقدم 👏',style:const TextStyle(color:Colors.white70,fontSize:12))])])),
      const SizedBox(height:20),Row(children:[const Expanded(child:Text('خطة اليوم',style:TextStyle(fontSize:20,fontWeight:FontWeight.w800))),
        TextButton.icon(onPressed:()=>taskDialog(context,data),icon:const Icon(Icons.add,size:18),label:const Text('مهمة جديدة'))]),
      WeekStrip(data:data),const SizedBox(height:14),
      if(tasks.isEmpty) EmptyState(onAdd:()=>taskDialog(context,data)) else ...periods.asMap().entries.map((entry){
        final group=tasks.where((t)=>t.period==entry.value).toList(); if(group.isEmpty)return const SizedBox.shrink();
        return Padding(padding:const EdgeInsets.only(bottom:13),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
          Row(children:[Icon(periodIcons[entry.key],size:19,color:mint),const SizedBox(width:8),Text(entry.value,style:const TextStyle(fontWeight:FontWeight.w800)),
            const SizedBox(width:8),Expanded(child:Divider(color:Theme.of(context).dividerColor))]),const SizedBox(height:7),
          ...group.map((t)=>TaskCard(task:t,data:data))]));}),
      const SizedBox(height:8),Container(padding:const EdgeInsets.all(15),decoration:BoxDecoration(color:Theme.of(context).colorScheme.surface,borderRadius:BorderRadius.circular(17)),
        child:const Row(children:[Icon(Icons.tips_and_updates_outlined,color:gold),SizedBox(width:10),Expanded(child:Text('اختار أهم 3 مهام، وسيب مساحة للراحة والطوارئ.',style:TextStyle(fontSize:13))) ]))
    ]);
  }
}

class PrayerCard extends StatelessWidget { const PrayerCard({super.key});
  @override Widget build(BuildContext context)=>Container(padding:const EdgeInsets.all(15),decoration:BoxDecoration(
    color:Theme.of(context).colorScheme.surface,borderRadius:BorderRadius.circular(21),border:Border.all(color:Theme.of(context).dividerColor.withOpacity(.35))),
    child:Row(children:[Container(width:48,height:48,decoration:BoxDecoration(color:mint.withOpacity(.14),borderRadius:BorderRadius.circular(15)),child:const Icon(Icons.mosque_outlined,color:mint,size:26)),
      const SizedBox(width:12),const Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
        Text('مواقيت الصلاة',style:TextStyle(color:muted,fontSize:12)),SizedBox(height:3),Text('اضبط مواعيد صلاتك',style:TextStyle(fontWeight:FontWeight.bold,fontSize:15)),
        Text('المواقيت الدقيقة ستُفعّل في تحديث لاحق',style:TextStyle(color:muted,fontSize:10))])),const Icon(Icons.chevron_left,color:muted)]));
}

class WeekStrip extends StatelessWidget { final MasarData data; const WeekStrip({super.key,required this.data});
  @override Widget build(BuildContext context){final start=data.selected.subtract(Duration(days:data.selected.weekday%7));
    return SizedBox(height:76,child:ListView.separated(scrollDirection:Axis.horizontal,itemCount:7,separatorBuilder:(_,__)=>const SizedBox(width:8),
      itemBuilder:(context,i){final d=start.add(Duration(days:i)),sel=DateUtils.isSameDay(d,data.selected),list=data.onDay(d);
        return InkWell(onTap:()=>data.setDay(d),borderRadius:BorderRadius.circular(15),child:AnimatedContainer(duration:const Duration(milliseconds:160),width:48,
          padding:const EdgeInsets.symmetric(vertical:8),decoration:BoxDecoration(color:sel?mint:Theme.of(context).colorScheme.surface,borderRadius:BorderRadius.circular(15),
            border:Border.all(color:sel?mint:Theme.of(context).dividerColor.withOpacity(.35))),child:Column(mainAxisAlignment:MainAxisAlignment.center,children:[
              Text(DateFormat('E','ar').format(d),style:TextStyle(fontSize:10,color:sel?navy:muted)),const SizedBox(height:4),
              Text('${d.day}',style:TextStyle(fontWeight:FontWeight.w900,fontSize:17,color:sel?navy:null)),const SizedBox(height:4),
              Container(width:18,height:3,decoration:BoxDecoration(color:list.isEmpty?muted.withOpacity(.25):list.every((t)=>t.done)?mint:gold,borderRadius:BorderRadius.circular(3))) ])));
      }));}
}

class TaskCard extends StatelessWidget { final MasarTask task; final MasarData data; const TaskCard({super.key,required this.task,required this.data});
  @override Widget build(BuildContext context){MasarPath? path;for(final p in data.paths){if(p.id==task.pathId){path=p;break;}} final c=path?.color??mint;
    return Container(margin:const EdgeInsets.only(bottom:8),padding:const EdgeInsets.all(12),decoration:BoxDecoration(color:Theme.of(context).colorScheme.surface,
      borderRadius:BorderRadius.circular(16),border:Border(right:BorderSide(color:c,width:4))),child:Row(children:[
      InkWell(onTap:()=>data.toggle(task),child:Container(width:26,height:26,decoration:BoxDecoration(shape:BoxShape.circle,color:task.done?mint:Colors.transparent,border:Border.all(color:task.done?mint:muted,width:1.5)),
        child:task.done?const Icon(Icons.check,size:17,color:navy):null)),const SizedBox(width:11),Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
          Text(task.title,style:TextStyle(fontWeight:FontWeight.w700,decoration:task.done?TextDecoration.lineThrough:null,color:task.done?muted:null)),
          if(task.note.isNotEmpty)Text(task.note,style:const TextStyle(color:muted,fontSize:11)),
          Text('${task.minutes} دقيقة${path==null?'':' • ${path.title}'}',style:const TextStyle(color:muted,fontSize:11))])),
      PopupMenuButton<String>(icon:const Icon(Icons.more_horiz,color:muted),onSelected:(v){if(v=='tomorrow')data.tomorrow(task);if(v=='delete')data.removeTask(task);},itemBuilder:(_)=>const [
        PopupMenuItem(value:'tomorrow',child:Text('تأجيل لبكرة')),PopupMenuItem(value:'delete',child:Text('حذف المهمة'))]) ]));
  }
}

class EmptyState extends StatelessWidget { final VoidCallback onAdd; const EmptyState({super.key,required this.onAdd});
  @override Widget build(BuildContext context)=>Container(width:double.infinity,padding:const EdgeInsets.all(23),decoration:BoxDecoration(color:Theme.of(context).colorScheme.surface,borderRadius:BorderRadius.circular(20)),
    child:Column(children:[const Icon(Icons.event_available_outlined,size:42,color:mint),const SizedBox(height:9),const Text('يومك لسه فاضي',style:TextStyle(fontSize:17,fontWeight:FontWeight.bold)),
      const SizedBox(height:5),const Text('ابدأ بمهمة واحدة صغيرة، وخلي مَسار يرتبها معاك.',style:TextStyle(color:muted),textAlign:TextAlign.center),const SizedBox(height:13),
      FilledButton(onPressed:onAdd,child:const Text('أضف أول مهمة'))]));
}

class PathsPage extends StatelessWidget { final MasarData data; const PathsPage({super.key,required this.data});
  @override Widget build(BuildContext context)=>ListView(padding:const EdgeInsets.fromLTRB(20,22,20,100),children:[
    const Text('مساراتك',style:TextStyle(fontSize:28,fontWeight:FontWeight.w900)),const Text('حوّل أهدافك الكبيرة لخطوات صغيرة قابلة للإنجاز.',style:TextStyle(color:muted)),const SizedBox(height:18),
    ...data.paths.map((p){final list=data.tasks.where((t)=>t.pathId==p.id).toList(),done=list.where((t)=>t.done).length,pct=list.isEmpty?0.0:done/list.length;
      return Container(margin:const EdgeInsets.only(bottom:12),padding:const EdgeInsets.all(16),decoration:BoxDecoration(color:Theme.of(context).colorScheme.surface,borderRadius:BorderRadius.circular(19)),
        child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Row(children:[Container(width:42,height:42,decoration:BoxDecoration(color:p.color.withOpacity(.15),borderRadius:BorderRadius.circular(13)),child:Icon(Icons.flag_outlined,color:p.color)),
          const SizedBox(width:11),Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text(p.title,style:const TextStyle(fontWeight:FontWeight.bold,fontSize:16)),
            Text('${p.category} • ${p.dailyMinutes} دقيقة يوميًا',style:const TextStyle(color:muted,fontSize:12))])),
          PopupMenuButton<String>(onSelected:(v){if(v=='delete')data.removePath(p);},itemBuilder:(_)=>const [PopupMenuItem(value:'delete',child:Text('حذف المسار'))])]),
          const SizedBox(height:14),ClipRRect(borderRadius:BorderRadius.circular(8),child:LinearProgressIndicator(value:pct,minHeight:7,color:p.color,backgroundColor:p.color.withOpacity(.12))),
          const SizedBox(height:7),Text(list.isEmpty?'أضف مهامًا لهذا المسار':'$done من ${list.length} مهام مكتملة',style:const TextStyle(color:muted,fontSize:12)),
          Align(alignment:AlignmentDirectional.centerEnd,child:TextButton.icon(onPressed:()=>taskDialog(context,data,pathId:p.id),icon:const Icon(Icons.add,size:17),label:const Text('أضف مهمة للمسار')))]));}),
    if(data.paths.isEmpty)EmptyState(onAdd:()=>pathDialog(context,data)) ]);
}

class WeekPage extends StatelessWidget { final MasarData data; const WeekPage({super.key,required this.data});
  @override Widget build(BuildContext context){final start=data.selected.subtract(Duration(days:data.selected.weekday%7));return ListView(padding:const EdgeInsets.fromLTRB(20,22,20,100),children:[
    const Text('نظرة الأسبوع',style:TextStyle(fontSize:28,fontWeight:FontWeight.w900)),const Text('شوف توزيع مجهودك قبل ما الأسبوع يخلص.',style:TextStyle(color:muted)),const SizedBox(height:18),
    ...List.generate(7,(i){final d=start.add(Duration(days:i)),list=data.onDay(d),done=list.where((t)=>t.done).length,sel=DateUtils.isSameDay(d,data.selected);
      return InkWell(onTap:()=>data.setDay(d),borderRadius:BorderRadius.circular(15),child:Container(margin:const EdgeInsets.only(bottom:9),padding:const EdgeInsets.all(14),
        decoration:BoxDecoration(color:sel?mint.withOpacity(.12):Theme.of(context).colorScheme.surface,borderRadius:BorderRadius.circular(15),border:Border.all(color:sel?mint:Theme.of(context).dividerColor.withOpacity(.3))),
        child:Row(children:[SizedBox(width:82,child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text(DateFormat('EEEE','ar').format(d),style:const TextStyle(fontWeight:FontWeight.bold)),Text(DateFormat('d MMM','ar').format(d),style:const TextStyle(color:muted,fontSize:11))])),
          Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text('${list.length} مهام • $done مكتملة',style:const TextStyle(fontSize:12)),const SizedBox(height:6),
            LinearProgressIndicator(value:list.isEmpty?0:done/list.length,color:mint,backgroundColor:mint.withOpacity(.12),minHeight:5)])),const SizedBox(width:8),const Icon(Icons.chevron_left,color:muted)])));
    }),FilledButton.icon(onPressed:()=>taskDialog(context,data),icon:const Icon(Icons.add),label:const Text('إضافة مهمة')) ]);}
}

class StatsPage extends StatelessWidget { final MasarData data; const StatsPage({super.key,required this.data});
  @override Widget build(BuildContext context){final all=data.tasks,done=all.where((t)=>t.done).length,mins=all.where((t)=>t.done).fold<int>(0,(a,t)=>a+t.minutes),rate=all.isEmpty?0.0:done/all.length;
    return ListView(padding:const EdgeInsets.fromLTRB(20,22,20,100),children:[const Text('إنجازك',style:TextStyle(fontSize:28,fontWeight:FontWeight.w900)),
      const Text('الأرقام هنا بتقيس اللي أنجزته فعلًا.',style:TextStyle(color:muted)),const SizedBox(height:18),
      Container(padding:const EdgeInsets.all(20),decoration:BoxDecoration(gradient:const LinearGradient(colors:[navy2,Color(0xFF2B4268)]),borderRadius:BorderRadius.circular(21)),
        child:Row(children:[SizedBox(width:90,height:90,child:Stack(alignment:Alignment.center,children:[SizedBox.expand(child:CircularProgressIndicator(value:rate,strokeWidth:8,backgroundColor:Colors.white24,color:mint)),
          Text('${(rate*100).round()}%',style:const TextStyle(color:Colors.white,fontSize:22,fontWeight:FontWeight.bold))])),const SizedBox(width:18),
          const Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text('معدل إتمام المهام',style:TextStyle(color:Colors.white,fontSize:17,fontWeight:FontWeight.bold)),Text('كل مهمة مكتملة خطوة لقدام.',style:TextStyle(color:Colors.white70,fontSize:12))]))])),
      const SizedBox(height:12),Row(children:[Expanded(child:StatBox(title:'كل المهام',value:'${all.length}',icon:Icons.checklist,color:mint)),const SizedBox(width:8),
        Expanded(child:StatBox(title:'مكتملة',value:'$done',icon:Icons.task_alt,color:gold)),const SizedBox(width:8),Expanded(child:StatBox(title:'دقائق منجزة',value:'$mins',icon:Icons.timer_outlined,color:Colors.lightBlueAccent))]),
      const SizedBox(height:20),const Text('التقدم حسب المسار',style:TextStyle(fontWeight:FontWeight.w800,fontSize:18)),const SizedBox(height:10),
      ...data.paths.map((p){final list=all.where((t)=>t.pathId==p.id).toList(),n=list.where((t)=>t.done).length;return Container(padding:const EdgeInsets.all(14),margin:const EdgeInsets.only(bottom:9),
        decoration:BoxDecoration(color:Theme.of(context).colorScheme.surface,borderRadius:BorderRadius.circular(15)),child:Column(children:[Row(children:[Expanded(child:Text(p.title,style:const TextStyle(fontWeight:FontWeight.bold))),Text('$n/${list.length}',style:const TextStyle(color:muted))]),
          const SizedBox(height:8),LinearProgressIndicator(value:list.isEmpty?0:n/list.length,color:p.color,backgroundColor:p.color.withOpacity(.12))]));}) ]);}
}
class StatBox extends StatelessWidget {final String title,value;final IconData icon;final Color color;const StatBox({super.key,required this.title,required this.value,required this.icon,required this.color});
  @override Widget build(BuildContext context)=>Container(padding:const EdgeInsets.all(11),decoration:BoxDecoration(color:Theme.of(context).colorScheme.surface,borderRadius:BorderRadius.circular(15)),
    child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Icon(icon,color:color,size:19),const SizedBox(height:10),Text(value,style:const TextStyle(fontSize:20,fontWeight:FontWeight.w900)),Text(title,style:const TextStyle(color:muted,fontSize:10))]));}

class SettingsPage extends StatelessWidget {final MasarData data;const SettingsPage({super.key,required this.data});
  @override Widget build(BuildContext context)=>ListView(padding:const EdgeInsets.fromLTRB(20,22,20,100),children:[const Text('الإعدادات',style:TextStyle(fontSize:28,fontWeight:FontWeight.w900)),
    const Text('خلّي مَسار مناسب لطريقتك.',style:TextStyle(color:muted)),const SizedBox(height:18),
    SwitchListTile(contentPadding:const EdgeInsets.symmetric(horizontal:14,vertical:4),tileColor:Theme.of(context).colorScheme.surface,shape:RoundedRectangleBorder(borderRadius:BorderRadius.circular(15)),
      value:data.dark,onChanged:(_)=>data.theme(),secondary:const Icon(Icons.dark_mode_outlined),title:const Text('المظهر الداكن'),subtitle:const Text('التبديل بين الفاتح والداكن')),
    const SizedBox(height:10),SettingTile(icon:Icons.notifications_active_outlined,title:'التنبيهات',subtitle:'تحتاج إعداد إشعارات Android في المرحلة التالية',onTap:()=>toast(context,'التنبيهات المجدولة لم تُفعّل بعد.')),
    SettingTile(icon:Icons.mosque_outlined,title:'مواقيت الصلاة',subtitle:'الموقع وطريقة الحساب والضبط اليدوي',onTap:()=>toast(context,'لن نعرض مواقيت تقريبية على أنها دقيقة.')),
    SettingTile(icon:Icons.backup_outlined,title:'النسخ الاحتياطي',subtitle:'البيانات محفوظة محليًا على الجهاز',onTap:()=>toast(context,'المزامنة السحابية غير مفعلة في هذه النسخة.')),
    const SizedBox(height:20),const Center(child:Text('مَسار • خطوتك الجاية تبدأ النهارده',style:TextStyle(color:muted,fontSize:12))) ]);}
class SettingTile extends StatelessWidget {final IconData icon;final String title,subtitle;final VoidCallback onTap;const SettingTile({super.key,required this.icon,required this.title,required this.subtitle,required this.onTap});
  @override Widget build(BuildContext context)=>ListTile(onTap:onTap,contentPadding:const EdgeInsets.symmetric(horizontal:14,vertical:4),leading:Icon(icon,color:mint),title:Text(title,style:const TextStyle(fontWeight:FontWeight.w700)),
    subtitle:Text(subtitle,style:const TextStyle(color:muted,fontSize:11)),trailing:const Icon(Icons.chevron_left,color:muted));}
void toast(BuildContext c,String s)=>ScaffoldMessenger.of(c).showSnackBar(SnackBar(content:Text(s)));

Future<void> taskDialog(BuildContext context,MasarData data,{String pathId=''}) async {
  final title=TextEditingController(),note=TextEditingController(),mins=TextEditingController(text:'30');String period=periods.first,selectedPath=pathId;DateTime date=data.selected;
  await showModalBottomSheet(context:context,isScrollControlled:true,backgroundColor:Theme.of(context).colorScheme.surface,builder:(ctx)=>StatefulBuilder(builder:(ctx,set)=>Padding(
    padding:EdgeInsets.fromLTRB(20,18,20,MediaQuery.of(ctx).viewInsets.bottom+18),child:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,crossAxisAlignment:CrossAxisAlignment.start,children:[
      Center(child:Container(width:42,height:4,decoration:BoxDecoration(color:muted.withOpacity(.4),borderRadius:BorderRadius.circular(4)))),const SizedBox(height:17),
      const Text('مهمة جديدة',style:TextStyle(fontSize:21,fontWeight:FontWeight.w900)),const SizedBox(height:12),
      TextField(controller:title,autofocus:true,decoration:const InputDecoration(labelText:'اسم المهمة',border:OutlineInputBorder())),const SizedBox(height:10),
      TextField(controller:note,decoration:const InputDecoration(labelText:'ملاحظات (اختياري)',border:OutlineInputBorder())),const SizedBox(height:10),
      DropdownButtonFormField<String>(value:period,decoration:const InputDecoration(labelText:'الفترة',border:OutlineInputBorder()),items:periods.map((p)=>DropdownMenuItem(value:p,child:Text(p))).toList(),onChanged:(v)=>set(()=>period=v??period)),const SizedBox(height:10),
      DropdownButtonFormField<String>(value:selectedPath.isEmpty?null:selectedPath,decoration:const InputDecoration(labelText:'المسار (اختياري)',border:OutlineInputBorder()),items:data.paths.map((p)=>DropdownMenuItem(value:p.id,child:Text(p.title))).toList(),onChanged:(v)=>set(()=>selectedPath=v??'')),
      const SizedBox(height:10),Row(children:[Expanded(child:Text('التاريخ: ${DateFormat('d MMM yyyy','ar').format(date)}')),TextButton(onPressed:()async{final d=await showDatePicker(context:ctx,initialDate:date,firstDate:DateTime(2020),lastDate:DateTime(2100));if(d!=null)set(()=>date=d);},child:const Text('تغيير التاريخ'))]),
      TextField(controller:mins,keyboardType:TextInputType.number,decoration:const InputDecoration(labelText:'المدة بالدقائق',border:OutlineInputBorder())),const SizedBox(height:15),
      SizedBox(width:double.infinity,child:FilledButton(onPressed:(){if(title.text.trim().isEmpty)return;data.addTask(MasarTask(id:DateTime.now().microsecondsSinceEpoch.toString(),title:title.text.trim(),note:note.text.trim(),period:period,
        minutes:(int.tryParse(mins.text)??30).clamp(5,1440).toInt(),date:DateUtils.dateOnly(date),pathId:selectedPath));Navigator.pop(ctx);},child:const Text('حفظ المهمة')))
    ])))));
}

Future<void> pathDialog(BuildContext context,MasarData data) async {
  final title=TextEditingController(),mins=TextEditingController(text:'60');String category='تعلم';
  await showModalBottomSheet(context:context,isScrollControlled:true,backgroundColor:Theme.of(context).colorScheme.surface,builder:(ctx)=>StatefulBuilder(builder:(ctx,set)=>Padding(
    padding:EdgeInsets.fromLTRB(20,20,20,MediaQuery.of(ctx).viewInsets.bottom+20),child:Column(mainAxisSize:MainAxisSize.min,crossAxisAlignment:CrossAxisAlignment.start,children:[
      const Text('مسار جديد',style:TextStyle(fontSize:21,fontWeight:FontWeight.w900)),const SizedBox(height:14),TextField(controller:title,decoration:const InputDecoration(labelText:'اسم الهدف أو المسار',border:OutlineInputBorder())),const SizedBox(height:10),
      DropdownButtonFormField<String>(value:category,decoration:const InputDecoration(labelText:'التصنيف',border:OutlineInputBorder()),items:['تعلم','دراسة','عبادة','صحة','شخصي','عمل'].map((e)=>DropdownMenuItem(value:e,child:Text(e))).toList(),onChanged:(v)=>set(()=>category=v??category)),const SizedBox(height:10),
      TextField(controller:mins,keyboardType:TextInputType.number,decoration:const InputDecoration(labelText:'الوقت المستهدف يوميًا بالدقائق',border:OutlineInputBorder())),const SizedBox(height:16),
      SizedBox(width:double.infinity,child:FilledButton(onPressed:(){if(title.text.trim().isEmpty)return;data.addPath(MasarPath(id:DateTime.now().microsecondsSinceEpoch.toString(),title:title.text.trim(),category:category,dailyMinutes:(int.tryParse(mins.text)??60).clamp(5,1440).toInt()));Navigator.pop(ctx);},child:const Text('إنشاء المسار')))
    ]))));
}
