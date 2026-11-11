import 'dart:async';
import 'package:flutter/material.dart';
import '../physics/hockey_simulation.dart';
import '../services/game_audio_event.dart';
import '../services/sound_service.dart';
import '../theme/game_design_system.dart';
import '../widgets/confetti_overlay.dart';

class AirHockeyPage extends StatefulWidget {
  const AirHockeyPage({super.key});
  @override
  State<AirHockeyPage> createState() => _AirHockeyPageState();
}

class _AirHockeyPageState extends State<AirHockeyPage>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  final confettiKey = GlobalKey<ConfettiOverlayState>();
  final _watch = Stopwatch()..start();
  final _owners = <int, bool>{};
  late final AnimationController _clock;
  HockeySimulation? _simulation;
  Timer? _serveTimer;
  int _last = 0, bottomScore = 0, topScore = 0;
  bool bot = true, playing = true, _paused = false, _serving = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _clock = AnimationController(vsync: this, duration: const Duration(seconds: 1))
      ..addListener(_tick)..repeat();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _paused = state != AppLifecycleState.resumed;
    _last = _watch.elapsedMicroseconds;
    _owners.clear();
    final s = _simulation;
    if (s != null) { s.bottomTarget = s.bottom; s.topTarget = s.top; }
  }

  void _tick() {
    final now = _watch.elapsedMicroseconds;
    final elapsed = (now - _last) / 1000000;
    _last = now;
    final s = _simulation;
    if (s == null || !playing || _serving || _paused || !mounted ||
        !(ModalRoute.of(context)?.isCurrent ?? true)) return;
    s.bot = bot;
    s.step(elapsed);
    for (final event in s.events) {
      switch (event) {
        case HockeyEvent.wall:
          unawaited(SoundService.instance.playEvent(GameSoundEvent.hockeyWallHit));
        case HockeyEvent.paddle:
          unawaited(SoundService.instance.playEvent(GameSoundEvent.hockeyPaddleHit));
        case HockeyEvent.goal:
          _goal(s.scorer == 0);
      }
    }
    setState(() {});
  }

  void _goal(bool human) {
    _serving = true;
    if (human) { bottomScore++; } else { topScore++; }
    _owners.clear();
    unawaited(SoundService.instance.playEvent(GameSoundEvent.hockeyGoal));
    if (bottomScore >= 5 || topScore >= 5) {
      playing = false;
      confettiKey.currentState?.burst(count: 34);
      unawaited(SoundService.instance.playEvent(human ? GameSoundEvent.humanVictory
        : (bot ? GameSoundEvent.opponentVictory : GameSoundEvent.friendVictory)));
      return;
    }
    _serveTimer?.cancel();
    _serveTimer = Timer(const Duration(milliseconds: 650), () {
      if (!mounted) return;
      setState(() {
        _simulation?.serve(towardTop: !human);
        _serving = false;
        _last = _watch.elapsedMicroseconds;
      });
    });
  }

  void _reset() {
    _serveTimer?.cancel();
    _owners.clear();
    setState(() {
      bottomScore = topScore = 0;
      playing = true;
      _serving = false;
      _simulation?.serve();
      _last = _watch.elapsedMicroseconds;
    });
    unawaited(SoundService.instance.playEvent(GameSoundEvent.uiSelect));
  }

  Widget _field(BuildContext context, BoxConstraints c) {
    if (c.maxWidth <= 0 || c.maxHeight / c.maxWidth < .27) return const SizedBox.shrink();
    final ratio = c.maxHeight / c.maxWidth;
    if (_simulation == null || (_simulation!.height - ratio).abs() > .001) {
      _simulation = HockeySimulation(height: ratio)..bot = bot;
      _owners.clear();
      _last = _watch.elapsedMicroseconds;
    }
    final s = _simulation!;
    Offset normalized(Offset p) => Offset(p.dx, p.dy / s.height);
    void target(bool lower, PointerEvent e) {
      final point = s.clampPaddle(e.localPosition / c.maxWidth, lower);
      if (lower) { s.bottomTarget = point; } else { s.topTarget = point; }
    }
    void release(PointerEvent e) {
      final lower = _owners.remove(e.pointer);
      if (lower == true) s.bottomTarget = s.bottom;
      if (lower == false) s.topTarget = s.top;
    }
    return Listener(
      behavior: HitTestBehavior.opaque,
      onPointerDown: (e) {
        if (!playing || _serving || _paused) return;
        final lower = e.localPosition.dy >= c.maxHeight / 2;
        if ((!lower && bot) || _owners.containsValue(lower)) return;
        _owners[e.pointer] = lower;
        target(lower, e);
      },
      onPointerMove: (e) { final lower = _owners[e.pointer]; if (lower != null) target(lower, e); },
      onPointerUp: release, onPointerCancel: release,
      child: RepaintBoundary(child: CustomPaint(size: Size(c.maxWidth, c.maxHeight),
        painter: _HockeyPainter(normalized(s.puck), normalized(s.bottom), normalized(s.top)))),
    );
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _serveTimer?.cancel();
    _clock.dispose();
    super.dispose();
  }

  @override Widget build(BuildContext context)=>ConfettiOverlay(key:confettiKey,child:GameBackdrop(palette:GamePalettes.sports,child:Padding(padding:const EdgeInsets.fromLTRB(14,8,14,12),child:Column(children:[
    GameHeroPanel(palette:GamePalettes.sports,title:'الهوكي الهوائي',subtitle:playing?(_serving?'استعد للإرسال التالي':'حرّك المضرب — أول من يسجل 5 يفوز'):(bottomScore>topScore?'فاز اللاعب 1 🎉':'فاز ${bot?'الروبوت':'اللاعب 2'} 🎉'),icon:Icons.sports_hockey_rounded,trailing:IconButton(onPressed:_reset,icon:const Icon(Icons.refresh_rounded,color:Colors.white))),
    const SizedBox(height:7),Row(children:[Expanded(child:ChoiceChip(label:const Text('ضد الروبوت'),selected:bot,onSelected:(_){bot=true;_reset();})),const SizedBox(width:8),Expanded(child:ChoiceChip(label:const Text('مع صديق'),selected:!bot,onSelected:(_){bot=false;_reset();}))]),const SizedBox(height:7),
    Row(mainAxisAlignment:MainAxisAlignment.center,children:[_Score(name:'اللاعب 1',score:bottomScore,color:const Color(0xFF075985)),const SizedBox(width:18),_Score(name:bot?'الروبوت':'اللاعب 2',score:topScore,color:const Color(0xFF9D174D))]),const SizedBox(height:8),
    Expanded(child:LayoutBuilder(builder:_field))
  ]))));
}
class _Score extends StatelessWidget{const _Score({required this.name,required this.score,required this.color});final String name;final int score;final Color color;@override Widget build(BuildContext context)=>Container(padding:const EdgeInsets.symmetric(horizontal:14,vertical:7),decoration:BoxDecoration(color:color.withAlpha(25),border:Border.all(color:color),borderRadius:BorderRadius.circular(16)),child:Text('$name  $score',style:TextStyle(color:color,fontWeight:FontWeight.w900,fontSize:16)));}
class _HockeyPainter extends CustomPainter{const _HockeyPainter(this.puck,this.bottom,this.top);final Offset puck,bottom,top;Offset p(Offset x,Size s)=>Offset(x.dx*s.width,x.dy*s.height);@override void paint(Canvas c,Size s){final rect=Offset.zero&s;c.drawRRect(RRect.fromRectAndRadius(rect,const Radius.circular(30)),Paint()..shader=const LinearGradient(colors:[Color(0xFF071B33),Color(0xFF0B3556),Color(0xFF071B33)],begin:Alignment.topCenter,end:Alignment.bottomCenter).createShader(rect));final line=Paint()..color=const Color(0x8838BDF8)..style=PaintingStyle.stroke..strokeWidth=3;c.drawLine(Offset(0,s.height/2),Offset(s.width,s.height/2),line);c.drawCircle(Offset(s.width/2,s.height/2),s.width*.14,line);_goal(c,s,top:true,color:const Color(0xFFF472B6));_goal(c,s,top:false,color:const Color(0xFF22D3EE));_disc(c,p(top,s),s.width*HockeySimulation.paddleRadius,const Color(0xFFF472B6));_disc(c,p(bottom,s),s.width*HockeySimulation.paddleRadius,const Color(0xFF22D3EE));_disc(c,p(puck,s),s.width*HockeySimulation.puckRadius,Colors.white);}
void _goal(Canvas c,Size s,{required bool top,required Color color}){final y=top?0.0:s.height;final inward=top?1.0:-1.0;final width=s.width*(HockeySimulation.goalRight-HockeySimulation.goalLeft);final left=(s.width-width)/2;final frame=Paint()..color=color..style=PaintingStyle.stroke..strokeWidth=6..strokeCap=StrokeCap.round;c.drawLine(Offset(left,y),Offset(left,y+inward*24),frame);c.drawLine(Offset(left+width,y),Offset(left+width,y+inward*24),frame);c.drawLine(Offset(left,y+inward*24),Offset(left+width,y+inward*24),frame);final net=Paint()..color=color.withAlpha(95)..strokeWidth=1.2;for(var i=1;i<6;i++){final x=left+width*i/6;c.drawLine(Offset(x,y),Offset(x,y+inward*24),net);}for(var i=1;i<3;i++){final ny=y+inward*24*i/3;c.drawLine(Offset(left,ny),Offset(left+width,ny),net);}}
void _disc(Canvas c,Offset center,double r,Color color){c.drawCircle(center,r,Paint()..color=const Color(0x55000000)..maskFilter=const MaskFilter.blur(BlurStyle.normal,8));c.drawCircle(center,r,Paint()..shader=RadialGradient(colors:[Colors.white,color]).createShader(Rect.fromCircle(center:center,radius:r)));} @override bool shouldRepaint(covariant _HockeyPainter old)=>true;}
