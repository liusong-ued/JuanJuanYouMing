import SwiftUI
import Carbon
import ImageIO
import UniformTypeIdentifiers
import QuickLookThumbnailing

struct PreviewIcon:View {
 let item:Icon
 @State private var thumbnail:NSImage?
 var body:some View{
 Image(nsImage:thumbnail ?? NSWorkspace.shared.icon(forFile:item.file.path))
 .resizable().scaledToFit().frame(width:30,height:30)
 .task(id:item.file){
 thumbnail=nil
 guard !item.folder else{return}
 let url=item.file
 if UTType(filenameExtension:url.pathExtension)?.conforms(to:.image)==true {
 let cg=await Task.detached(priority:.utility){ () -> CGImage? in
 guard let src=CGImageSourceCreateWithURL(url as CFURL,nil) else{return nil}
 return CGImageSourceCreateThumbnailAtIndex(src,0,[kCGImageSourceCreateThumbnailFromImageAlways:true,kCGImageSourceCreateThumbnailWithTransform:true,kCGImageSourceThumbnailMaxPixelSize:90] as CFDictionary)
 }.value
 guard !Task.isCancelled else{return}
 if let cg {thumbnail=NSImage(cgImage:cg,size:.zero);return}
 }
 let req=QLThumbnailGenerator.Request(fileAt:url,size:CGSize(width:32,height:32),scale:2,representationTypes:.thumbnail)
 if let rep=try? await QLThumbnailGenerator.shared.generateBestRepresentation(for:req), !Task.isCancelled {thumbnail=rep.nsImage}
 }
 }
}
struct DownTip:Shape{
 func path(in r:CGRect)->Path{
 var p=Path()
 p.move(to:CGPoint(x:r.minX,y:0))
 p.addLine(to:CGPoint(x:r.midX,y:r.maxY))
 p.addLine(to:CGPoint(x:r.maxX,y:0))
 p.closeSubpath()
 return p
 }
}
struct TipAnchor:PreferenceKey{
 static var defaultValue:Anchor<CGRect>?{nil}
 static func reduce(value:inout Anchor<CGRect>?,nextValue:()->Anchor<CGRect>?){if let a=nextValue(){value=a}}
}
struct HideTrack:NSViewRepresentable{
 class Marker:NSView{
 override func viewDidMoveToWindow(){
 super.viewDidMoveToWindow()
 DispatchQueue.main.async{[weak self] in
 guard let scroll=self?.enclosingScrollView else{return}
 scroll.scrollerStyle = .overlay
 scroll.hasVerticalScroller=false
 scroll.hasHorizontalScroller=false
 }
 }
 }
 func makeNSView(context:Context)->Marker{Marker()}
 func updateNSView(_ v:Marker,context:Context){}
}
enum Ink {
 static func rgb(_ hex:Int)->Color {
  Color(.sRGB,red:Double(hex>>16)/255,green:Double(hex>>8 & 255)/255,blue:Double(hex & 255)/255)
 }
 static let m1=rgb(0xF7F8FA),m2=rgb(0xF2F3F5),m3=rgb(0xE4E5EA),m4=rgb(0xC8CCD5),m5=rgb(0xA8ADB8),m6=rgb(0x85909C),m7=rgb(0x6B7684),m8=rgb(0x4E5969),m9=rgb(0x272E3B),m10=rgb(0x1D2129),blue=rgb(0x0364FA)
}
enum Artwork:String {
 case folder,document,chart,cursor,grip,arrow,undo
 private static let cache=NSCache<NSString,NSImage>()
 var image:Image {
  let key=rawValue as NSString
  if let cached=Self.cache.object(forKey:key){return Image(nsImage:cached)}
  let path=Bundle.main.resourceURL!.appendingPathComponent("DesignAssets/"+rawValue+".png")
  guard let src=NSImage(contentsOf:path) else{return Image(systemName:"photo")}
  Self.cache.setObject(src,forKey:key)
  return Image(nsImage:src)
 }
 func icon(_ size:CGFloat)->some View{image.resizable().interpolation(.high).frame(width:size,height:size)}
}
struct Grip:View{
 @State private var highlighted=false
 var dragging=false
 var body:some View{
 Artwork.grip.image.renderingMode(.template).resizable().frame(width:11,height:11)
 .foregroundStyle(dragging || highlighted ? Ink.m9:Ink.m4).frame(width:16,height:30)
 .animation(.easeOut(duration:0.09),value:highlighted)
 .background{if !dragging{MouseRegion(cursor:.openHand){highlighted=$0}.frame(width:26,height:44)}}
 }
}
struct HandleStrip:NSViewRepresentable{
 var begin:(CGFloat)->Void
 var drag:(CGFloat)->Void
 var end:(CGFloat)->Void
 class Strip:NSView{
 var callbacks:HandleStrip?
 override var isFlipped:Bool{true}
 override var mouseDownCanMoveWindow:Bool{false}
 override func acceptsFirstMouse(for event:NSEvent?)->Bool{true}
 override func resetCursorRects(){addCursorRect(bounds,cursor:.openHand)}
 override func mouseDown(with event:NSEvent){callbacks?.begin(convert(event.locationInWindow,from:nil).y)}
 override func mouseDragged(with event:NSEvent){NSCursor.closedHand.set();callbacks?.drag(convert(event.locationInWindow,from:nil).y)}
 override func mouseUp(with event:NSEvent){callbacks?.end(convert(event.locationInWindow,from:nil).y);(window as? PanelWindow)?.refreshMouse(event.locationInWindow)}
 }
 func makeNSView(context:Context)->Strip{let s=Strip();s.callbacks=self;return s}
 func updateNSView(_ v:Strip,context:Context){v.callbacks=self}
}
struct DragLayer:View{
 @ObservedObject var model:Model
 @Binding var position:ScrollPosition
 let offset:CGFloat
 let travel:CGFloat
 let height:CGFloat
 @State private var source:Int?
 @State private var y:CGFloat=0
 @State private var active=false
 func slot(_ point:CGFloat)->Int{min(model.items.count,max(0,Int(floor((offset+point+22)/44))))}
 var body:some View{
 ZStack(alignment:.topLeading){
 HandleStrip(begin:{point in
 let index=Int((offset+point)/44)
 if model.items.indices.contains(index){source=index;y=point}
 },drag:{point in
 active=true;y=point
 },end:{point in
 if active,let i=source{model.moveRow(i,slot(point))}
 source=nil;active=false
 }).frame(width:26,height:max(0,min(height,CGFloat(model.items.count)*44-offset)))
 .padding(.leading,19)
 if active,let i=source,model.items.indices.contains(i){
 Capsule().fill(Color.accentColor).frame(height:2).padding(.horizontal,24).offset(y:min(height-2,max(0,CGFloat(slot(y))*44-offset-2)))
 HStack(spacing:8){
 Grip(dragging:true)
 Text(model.items[i].file.lastPathComponent).lineLimit(1).truncationMode(.middle).frame(maxWidth:175,alignment:.leading)
 }.padding(.horizontal,8).frame(height:34).background(.white,in:RoundedRectangle(cornerRadius:9)).overlay(RoundedRectangle(cornerRadius:9).stroke(.black.opacity(0.16))).shadow(color:.black.opacity(0.12),radius:4,y:2).offset(x:24,y:max(0,min(height-34,y-17))).allowsHitTesting(false)
 }
 }.frame(maxWidth:.infinity,maxHeight:.infinity,alignment:.topLeading)
 .onDisappear{source=nil;active=false}
 .task(id:active){
 guard active else{return}
 while !Task.isCancelled{
 do{try await Task.sleep(for:.milliseconds(24))}catch{return}
 let speed=y<42 ? -min(16,2+(42-y)*0.34) : y>height-42 ? min(16,2+(y-height+42)*0.34):0
 if speed != 0 {position.scrollTo(y:max(0,min(travel,liveOffset+speed)))}
 }
 }
 .onChange(of:offset,initial:true){_,o in liveOffset=o}
 }
 @State private var liveOffset:CGFloat=0
}
struct SlimList<Content:View>:View{
 @ObservedObject var model:Model
 @ViewBuilder var content:()->Content
 @State private var position=ScrollPosition(edge:.top)
 @State private var geometry=CGSize.zero
 @State private var initial:CGFloat?
 @State private var hovering=false
 var body:some View{
 GeometryReader{proxy in
 let height=proxy.size.height
 let travel=max(0,geometry.height-height)
 let rail=max(0,height-12)
 let length=min(rail,max(28,rail*height/max(1,geometry.height)))
 let range=max(1,rail-length)
 ScrollView(.vertical,showsIndicators:false){content().background(HideTrack())}.scrollIndicators(.never).scrollPosition($position)
 .onScrollGeometryChange(for:CGSize.self){g in CGSize(width:g.contentOffset.y,height:g.contentSize.height)} action:{_,next in geometry=next}
 .overlay{DragLayer(model:model,position:$position,offset:geometry.width,travel:travel,height:height)}
 .overlay(alignment:.topTrailing){
 if travel>0{
 Capsule().fill(hovering || initial != nil ? Ink.m5:Ink.m4)
 .frame(width:hovering || initial != nil ? 9:8,height:length).frame(width:16)
 .contentShape(Rectangle()).onHover{hovering=$0}
 .gesture(DragGesture(minimumDistance:0,coordinateSpace:.global).onChanged{event in
 let start=initial ?? geometry.width
 initial=start
 position.scrollTo(y:min(travel,max(0,start+event.translation.height*travel/range)))
 }.onEnded{_ in initial=nil})
 .offset(y:6+range*min(1,max(0,geometry.width/travel)))
 }
 }
 }
 }
}

class Model:ObservableObject {
 @Published var items=[Icon]()
 @Published var completedCount:Int?
 @Published var pattern="{升序}" {didSet{if oldValue != pattern{completedCount=nil}}}
 @Published var find="" {didSet{if oldValue != find{completedCount=nil}}}
 @Published var start="1" {didSet{if oldValue != start{completedCount=nil}}}
 @Published var edits=[Int:String](); @Published var message=""; @Published var shortcut="未设置"
 @Published var helpVisible=false
 @Published private(set) var trusted=AXIsProcessTrusted()
 private var manualOrder=false
 func refreshTrust(){
  let now=AXIsProcessTrusted()
  guard now != trusted else{return}
  trusted=now
  if now,items.first?.fallback==true,!manualOrder,!modified,completedCount==nil {
   let next=orderedSelection(items)
   if next.first?.fallback==false{items=next;selectionRevision += 1}
  }
 }
 @Published var recording=false
 var usesNumber:Bool{numbered(pattern)}
 var modified:Bool{!edits.isEmpty}
 var values:[String] {let v=completedCount != nil ? items.map{$0.file.lastPathComponent} : generate(items,find,pattern,Int(start).flatMap{(0...999999999999).contains($0) ? $0:nil} ?? 0);return v.indices.map{edits[$0] ?? v[$0]}}
 // Keep a draft across an empty selection, keyed by path and file identity.
 private var draft:(icons:[Icon],names:[Int:String])?
 @Published var selectionRevision=0
 func resetSelection(){
  completedCount=nil;draft=nil;items=[];edits=[:];message=""
 }
 func load(automatic:Bool=false){
  refreshTrust()
  do{accept(try readIcons([]),automatic:automatic)}
  catch{
   if !modified{items=[];completedCount=nil}
   message=error.localizedDescription
  }
 }
 func accept(_ raw:[Icon],automatic:Bool){
  let current=Dictionary(uniqueKeysWithValues:raw.map{($0.file,$0)})
  func matches(_ previous:[Icon])->Bool{
   previous.count==raw.count && previous.allSatisfy{current[$0.file]?.id==$0.id}
  }
  let same=matches(items)
  if same && (modified || manualOrder || completedCount != nil ||
      (automatic && items.first?.fallback != true && items.first?.view == raw.first?.view)){
   if !message.isEmpty{message=""}
   return
  }
  if modified && !automatic {
   let a=NSAlert();a.messageText="切换选区并放弃手动修改？";a.addButton(withTitle:"保留修改");a.addButton(withTitle:"切换选区")
   if a.runModal() != .alertSecondButtonReturn{return}
  }
  let restore=draft.flatMap{matches($0.icons) ? $0:nil}
  if automatic && modified {draft=(items,edits)}
  else if restore != nil || !automatic {draft=nil}
  if !same{completedCount=nil}
  manualOrder=false
  let next=orderedSelection(raw)
  if let restore {
   let latest=Dictionary(uniqueKeysWithValues:next.map{($0.file,$0)})
   items=restore.icons.compactMap{latest[$0.file]};edits=restore.names
  }else{items=next;edits=[:]}
  message="";selectionRevision += 1
 }
 func moveRow(_ i:Int,_ slot:Int){
 guard items.indices.contains(i),slot>=0,slot<=items.count,slot != i,slot != i+1 else{return}
 completedCount=nil
 manualOrder=true
 var order=Array(items.indices)
 order.move(fromOffsets:IndexSet(integer:i),toOffset:slot)
 let originals=items,custom=edits
 items=order.map{originals[$0]}
 edits=Dictionary(uniqueKeysWithValues:order.enumerated().compactMap{j,k in custom[k].map{(j,$0)}})
 }
 func save(){
  do{
   guard let n=Int(usesNumber ? start : "0"),(0...999999999999).contains(n) else {throw Problem("请输入不超过 12 位的非负整数")}
   let changes=try plan(items,values)
   try check(changes)
   if changes.contains(where:{!$0.icon.folder && $0.icon.file.pathExtension != $0.to.pathExtension}){
    let a=NSAlert();a.messageText="确认更改扩展名？";a.informativeText="更改扩展名不会转换文件格式，可能影响打开方式";a.addButton(withTitle:"取消");a.addButton(withTitle:"继续重命名")
    if a.runModal() != .alertSecondButtonReturn{return}
   }
   try apply(changes)
   if !restore(changes){let a=NSAlert();a.messageText="已重命名，未能确认所有图标的位置";a.runModal()}
   // Keep the committed names visible without applying prefixes or replacements twice.
   completedCount=changes.filter{$0.icon.file.lastPathComponent != $0.to.lastPathComponent}.count
   items=changes.map{change in
    let i=change.icon
    return Icon(file:change.to,x:i.x,y:i.y,id:i.id,size:i.size,folder:i.folder,free:i.free,list:i.list,fallback:i.fallback,view:i.view)
   }
   edits=[:];message="";selectionRevision += 1
  }catch{let a=NSAlert();a.messageText="未完成重命名";a.informativeText=error.localizedDescription;a.runModal()}
 }
 func close(){Delegate.shared.stop();resetSelection();pattern="{升序}";find="";start="1";NSApp.keyWindow?.orderOut(nil);NSApp.hide(nil)}
}
class InputArea:NSView{
 override func hitTest(_ point:NSPoint)->NSView?{nil}
 override func viewDidMoveToWindow(){
  super.viewDidMoveToWindow()
  (window as? PanelWindow)?.areas.add(self)
 }
}
struct PreserveFocus:NSViewRepresentable{
 func makeNSView(context:Context)->InputArea{InputArea()}
 func updateNSView(_ v:InputArea,context:Context){}
}
struct MouseRegion:NSViewRepresentable {
 var cursor:NSCursor?
 var update:(Bool)->Void
 final class Region:NSView {
 var cursor:NSCursor?
 var changed:((Bool)->Void)?
 var inside=false
 override func hitTest(_ point:NSPoint)->NSView?{nil}
 override func viewDidMoveToWindow(){
 super.viewDidMoveToWindow()
 (window as? PanelWindow)?.regions.add(self)
 }
 override func updateTrackingAreas(){
 super.updateTrackingAreas()
 for t in trackingAreas where t.owner as? Region === self {removeTrackingArea(t)}
 addTrackingArea(NSTrackingArea(rect:.zero,options:[.activeInKeyWindow,.mouseEnteredAndExited,.inVisibleRect],owner:self,userInfo:nil))
 }
 func setInside(_ value:Bool){
 if inside != value {inside=value;changed?(value)}
 }
 override func mouseExited(with event:NSEvent){if inside && cursor != nil {NSCursor.arrow.set()};setInside(false)}
 override func mouseEntered(with event:NSEvent){setInside(true);cursor?.set()}
 }
 func makeNSView(context:Context)->Region{Region()}
 func updateNSView(_ view:Region,context:Context){view.cursor=cursor;view.changed=update}
}
struct HelpCardShape:Shape {
 let arrowX:CGFloat
 func path(in r:CGRect)->Path {
  let y=r.minY+11, x=arrowX
  var p=Path()
  p.move(to:CGPoint(x:x-13,y:y))
  p.addCurve(to:CGPoint(x:x-2,y:2),control1:CGPoint(x:x-9,y:y),control2:CGPoint(x:x-5,y:5))
  p.addQuadCurve(to:CGPoint(x:x+2,y:2),control:CGPoint(x:x,y:0))
  p.addCurve(to:CGPoint(x:x+13,y:y),control1:CGPoint(x:x+5,y:5),control2:CGPoint(x:x+9,y:y))
  let right=r.maxX,bottom=r.maxY
  for (corner,end) in [(CGPoint(x:right,y:y),CGPoint(x:right,y:bottom)),(CGPoint(x:right,y:bottom),CGPoint(x:0,y:bottom)),(CGPoint(x:0,y:bottom),CGPoint(x:0,y:y)),(CGPoint(x:0,y:y),CGPoint(x:x-13,y:y))] {
   p.addArc(tangent1End:corner,tangent2End:end,radius:11)
  }
  p.closeSubpath()
  return p
 }
}
struct HelpPanel:View {
 let arrowX:CGFloat
 private func section(_ title:String,_ lines:[String])->some View {
  VStack(alignment:.leading,spacing:10){
   Text(title).font(.system(size:15,weight:.semibold))
   ForEach(Array(lines.enumerated()),id:\.offset){i,line in
    HStack(alignment:.top,spacing:9){
     Text(String(i+1)).font(.system(size:11,weight:.semibold)).frame(width:19,height:19).background(Ink.m2,in:Circle())
     Text(line).lineSpacing(3).fixedSize(horizontal:false,vertical:true).padding(.top,1)
    }
   }
  }
 }
 var body:some View{
  let card=HelpCardShape(arrowX:arrowX)
  VStack(alignment:.leading,spacing:14){
   section("如何使用",[
    "先在访达中框选文件/文件夹，文件会展示在下方",
    "选「数字升序/降序」进行编号，支持输入前后缀，选「原名称」可在原名前后追加编号",
    "预览无误后，点击「重命名」"])
   Ink.m3.frame(height:1)
   section("高级功能",[
    "支持批量查找替换原名中的字符",
    "文件默认使用访达从左到右、从上到下的顺序，可拖动调整排序",
    "可先批量生成结果，再单独修改个别文件名",
    "支持快捷键唤起"])
   Ink.m3.frame(height:1)
   VStack(alignment:.leading,spacing:10){
    Text("反馈问题").font(.system(size:15,weight:.semibold))
    HStack(spacing:0){
     Text("邮箱：")
     Text("liusong.ued@foxmail.com").textSelection(.enabled)
    }
   }
  }.foregroundStyle(Ink.m10).font(.system(size:13)).padding(18).padding(.top,11)
   .frame(width:384).fixedSize(horizontal:false,vertical:true)
   .background(card.fill(Color.white).shadow(color:.black.opacity(0.16),radius:9,y:4))
   .overlay(card.stroke(.black.opacity(0.14),lineWidth:0.8).allowsHitTesting(false))
   .contentShape(card).environment(\.colorScheme,.light)
 }
}
struct Feedback:ViewModifier{
 @Environment(\.isEnabled) var enabled
 @State private var over=false
 var field=false
 var dark=false
 func body(content:Content)->some View{
 content.contentShape(Rectangle()).overlay{
 RoundedRectangle(cornerRadius:field ? 9:8)
 .fill((dark ? Color.white:Color.black).opacity(over && enabled ? (dark ? 0.14:0.055):0))
 .overlay(RoundedRectangle(cornerRadius:9).stroke(.black.opacity(field && over && enabled ? 0.19:0)))
 .allowsHitTesting(false)
 }.background{
 MouseRegion(cursor:enabled ? (field ? NSCursor.iBeam : NSCursor.pointingHand):nil){over=$0}
 }.onDisappear{if over{NSCursor.arrow.set();over=false}}
 }
}
struct ShortcutStyle:ButtonStyle{
 func makeBody(configuration c:Configuration)->some View{
 c.label.opacity(c.isPressed ? 0.5:1).modifier(Feedback())
 }
}
struct Bare:ButtonStyle{
 var inset:CGFloat=8
 func makeBody(configuration c:Configuration)->some View{
 c.label.padding(.horizontal,inset).frame(height:26).opacity(c.isPressed ? 0.5:1).modifier(Feedback())
 }
}
struct Surface:ViewModifier{
 var active=false
 func body(content:Content)->some View{
 content.padding(.horizontal,12).frame(height:38).background(Ink.m1,in:RoundedRectangle(cornerRadius:11)).overlay(RoundedRectangle(cornerRadius:11).strokeBorder(active ? Ink.m9:Ink.m3,lineWidth:1)).background(PreserveFocus()).modifier(Feedback(field:true))
 }
}
struct Chip:ButtonStyle{
 var dark=false
 @Environment(\.isEnabled) private var enabled
 func makeBody(configuration c:Configuration)->some View{
 let colors:[Color] = dark ? (enabled ? [Ink.rgb(0x373737),Ink.rgb(0x171717)] : [Ink.rgb(0xAAAAAA),Ink.rgb(0xAAAAAA)]) : [.white,Ink.rgb(0xFAFAFA)]
 return c.label.font(.system(size:13,weight:.semibold)).padding(.horizontal,14).frame(width:dark ? 120:nil,height:34)
 .foregroundStyle(dark ? (enabled ? Color.white:Ink.rgb(0xD6D6D6)):Ink.m10)
 .background(LinearGradient(colors:colors,startPoint:.top,endPoint:.bottom),in:RoundedRectangle(cornerRadius:10))
 .overlay(RoundedRectangle(cornerRadius:10).strokeBorder(dark ? Color.clear:Ink.m3))
 .opacity(c.isPressed ? 0.55:1).modifier(Feedback(dark:dark))
 }
}
struct TitleGroup:View{
 @ObservedObject var m:Model
 @State private var hover=false
 var body:some View{
 HStack(spacing:6){
 Text("卷卷有名").font(.system(size:19,weight:.heavy))
 Button{m.helpVisible.toggle()}label:{
 Image(systemName:"questionmark").font(.system(size:11,weight:.bold)).foregroundStyle(Ink.m6).frame(width:19,height:19).background(hover || m.helpVisible ? Ink.m4:Ink.m3.opacity(0.5),in:Circle()).frame(width:26,height:26).contentShape(Rectangle())
 }.buttonStyle(.plain).background{MouseRegion(cursor:.pointingHand){hover=$0}}.help("使用说明与反馈").accessibilityLabel("使用说明与反馈")
 }.foregroundStyle(Ink.m10)
 }
}
struct TitleActions:View{
 static let trailing:CGFloat=12
 @ObservedObject var m:Model
 var body:some View{
 HStack(spacing:10){
 Button{Delegate.shared.record()}label:{Text(m.recording ? "按下组合键 · Esc 取消" : "快捷键  "+m.shortcut).font(.system(size:12,weight:.semibold)).padding(.horizontal,8).frame(height:26).background(Ink.m3.opacity(0.5),in:RoundedRectangle(cornerRadius:7)).contentShape(Rectangle())}.buttonStyle(ShortcutStyle()).help("设置快捷键，用 ⌃、⌥ 或 ⌘ 搭配字母或数字")
 }.buttonStyle(Bare()).font(.system(size:13)).foregroundStyle(Ink.m10)
 }
}
struct SelectionArt:View {
 let time:Double
 private func ease(_ start:Double,_ duration:Double)->Double {
  let x=min(1,max(0,(time-start)/duration))
  return x*x*(3-2*x)
 }
 var body:some View{
  let approach=ease(0.18,0.55), drag=ease(0.92,1.28), fade=1-ease(3.65,0.5)
  let press=ease(0.71,0.11)-ease(0.86,0.16)
  let x=16+180*drag, y=6+105*drag
  ZStack(alignment:.topLeading){
   // The exported PNGs already include rotation and shadow.
   Artwork.folder.icon(73.5).position(x:54.28,y:73.32)
   Artwork.document.icon(73.5).position(x:157.25,y:70.20)
   Artwork.chart.icon(60).position(x:104.41,y:43)
   RoundedRectangle(cornerRadius:9).fill(Ink.blue.opacity(0.05))
    .overlay(RoundedRectangle(cornerRadius:9).strokeBorder(Ink.blue,lineWidth:1))
    .frame(width:x-16,height:y-6).offset(x:16,y:6).opacity(ease(0.92,0.13)*fade)
   Circle().stroke(Ink.blue.opacity(0.48),lineWidth:1.3).frame(width:26,height:26)
    .scaleEffect(0.15+ease(0.73,0.45)).position(x:16,y:6).opacity(ease(0.71,0.09)-ease(0.84,0.34))
   Artwork.cursor.icon(36).scaleEffect(1-press*0.19,anchor:UnitPoint(x:0.22,y:0.22))
    .offset(x:x-8-12*drag+20*(1-approach),y:y-8-9*drag+16*(1-approach)).opacity(ease(0,0.29)*fade)
  }.frame(width:212,height:130)
 }
}
struct SelectionHint:View {
 @Environment(\.accessibilityReduceMotion) var reduceMotion
 @State private var start=Date()
 var body:some View {
  GeometryReader{ geo in
   let scale=min(1,max(0.42,(geo.size.height-48)/130))
   VStack(spacing:8){
    TimelineView(.animation(minimumInterval:1/30,paused:reduceMotion)){ tick in
     SelectionArt(time:reduceMotion ? 3:tick.date.timeIntervalSince(start).truncatingRemainder(dividingBy:4.8))
    }.frame(width:212,height:130).scaleEffect(scale).frame(width:212*scale,height:130*scale).offset(y:-1).accessibilityHidden(true)
    Text("先在访达中框选文件或文件夹").font(.system(size:13)).foregroundStyle(Ink.m6)
   }.frame(maxWidth:.infinity,maxHeight:.infinity)
  }
 }
}
struct Screen:View{
 @ObservedObject var m:Model
 @FocusState var focus:Int?
 @State private var tip:Int?
 func blur(){
 focus=nil
 NSApp.keyWindow?.makeFirstResponder(nil)
 tip=nil
 }

 @State private var panelWidth:CGFloat=590
 var column:CGFloat{298+(panelWidth-700)*0.44}
 func input(_ hint:String,_ value:Binding<String>,_ index:Int)->some View{
 TextField("",text:value).textFieldStyle(.plain).accessibilityLabel(hint).focused($focus,equals:index)
 .overlay(alignment:.leading){
  if value.wrappedValue.isEmpty && focus != index {Text(hint).foregroundStyle(Ink.m5).allowsHitTesting(false)}
 }.modifier(Surface(active:focus==index)).onTapGesture{if index != -3 || m.usesNumber{focus=index}}
 }
 func insert(_ token:String){
 if (m.pattern=="{升序}" || m.pattern=="{降序}") && (token=="{升序}" || token=="{降序}" || token=="{匹配}") {m.pattern=token;focus = -2}
 else if focus == -2, let tv=NSApp.keyWindow?.firstResponder as? NSTextView,tv.string==m.pattern {tv.insertText(token,replacementRange:tv.selectedRange())}
 else {m.pattern = m.pattern=="{升序}" || m.pattern=="{降序}" ? token : m.pattern+token;focus = -2}
 }
 var rules:some View{
 VStack(spacing:12){
 input("查找 (可选)",$m.find,-1)
 HStack(spacing:12){
 input(m.find.isEmpty ? "重命名为…" : "替换为，留空删除",$m.pattern,-2)
 Text("开始数字").foregroundStyle(Ink.m6).opacity(m.usesNumber ? 1:0.5)
 input("1",$m.start,-3).frame(width:72).disabled(!m.usesNumber).opacity(m.usesNumber ? 1:0.5)
 }
 HStack(spacing:9){
 Button(m.find.isEmpty ? "原名称":"当前查找项"){insert(m.find.isEmpty ? "{原名}":"{匹配}")}.background(PreserveFocus())
 Button("数字升序"){insert("{升序}")}.background(PreserveFocus())
 Button("数字降序"){insert("{降序}")}.background(PreserveFocus())
 Spacer()
 }.buttonStyle(Chip())
 }.padding(.horizontal,24).padding(.vertical,18)
 }
 func row(_ i:Int,_ value:String)->some View{
 let item=m.items[i], custom=m.edits[i] != nil
 return HStack(spacing:10){
 Grip().accessibilityLabel("拖动调整顺序")
 PreviewIcon(item:item).id(item.file)
 Text(item.file.lastPathComponent).lineLimit(1).truncationMode(.middle).frame(width:column-101,alignment:.leading).help(item.file.lastPathComponent)
 Artwork.arrow.icon(13).frame(width:15)
 HStack(spacing:2){
 TextField("新名称",text:Binding(get:{m.edits[i] ?? value},set:{if $0 != value {m.edits[i]=$0}})).textFieldStyle(.plain).focused($focus,equals:i).onSubmit{focus=i+1<m.items.count ? i+1:nil}
 }.padding(.horizontal,8).frame(height:32).background(custom ? Ink.m2:Ink.m1,in:RoundedRectangle(cornerRadius:8)).overlay(RoundedRectangle(cornerRadius:8).strokeBorder(focus==i ? Ink.m9:Ink.m3)).background(PreserveFocus()).modifier(Feedback(field:true)).onTapGesture{focus=i}
 Button{blur();m.edits[i]=nil}label:{Artwork.undo.icon(13).frame(width:18,height:26)}.opacity(custom ? 1:0).disabled(!custom) .accessibilityLabel("撤销自定义名称")
 .background{MouseRegion(cursor:nil){on in if on && custom {tip=i} else if tip==i{tip=nil}}}
 .onDisappear{if tip==i{tip=nil}}
 .anchorPreference(key:TipAnchor.self,value:.bounds){tip==i && custom ? $0:nil}
 }.padding(.trailing,22).frame(height:42).buttonStyle(Bare(inset:4))
 }
 var body:some View{
 let v=m.values
 let count=m.items.indices.filter{m.items[$0].file.lastPathComponent != v[$0]}.count
 VStack(spacing:0){
 Ink.m3.frame(height:1)
 rules
 Ink.m3.frame(height:1)
 if !m.items.isEmpty{
 HStack(spacing:0){
 HStack(spacing:8){Text("预览").fontWeight(.semibold);if m.items.first?.fallback==true{
 Text("拖拽文件排序").foregroundStyle(Ink.m6).font(.system(size:13)).task{
  while !Task.isCancelled {
   m.refreshTrust()
   do{try await Task.sleep(for:.seconds(1))}catch{return}
  }
 }
 }}.frame(width:column,alignment:.leading)
 if m.modified {Button{blur();m.edits=[:]}label:{Text("撤销全部自定义名称")}.buttonStyle(Bare())}
 else {Text("点击输入框自定义名称").foregroundStyle(Ink.m6).padding(.leading,8)}
 Spacer(minLength:0)
 }.padding(.horizontal,24).frame(height:34)
 if !m.message.isEmpty {Text(m.message).foregroundStyle(Ink.m6).padding(.horizontal,24).fixedSize(horizontal:false,vertical:true)}
 }
 if m.items.isEmpty{
 VStack(spacing:10){
 if m.message.isEmpty{SelectionHint()}
 else{Text(m.message).multilineTextAlignment(.center).foregroundStyle(Ink.m6).padding(.horizontal,20)}
 }.frame(maxWidth:.infinity,maxHeight:.infinity).background(Ink.m1,in:RoundedRectangle(cornerRadius:16)).padding(.horizontal,24).padding(.vertical,16)
 }else{
 SlimList(model:m){LazyVStack(spacing:2){ForEach(v.indices,id:\.self){i in if i<m.items.count{row(i,v[i])}}}.padding(.horizontal,24).padding(.bottom,12)}.id(m.selectionRevision)
 }
 Ink.m3.frame(height:1)
 HStack(spacing:10){
 if let saved=m.completedCount,count==0{
  Text("已重命名 \(saved) 项，可继续在访达中选择文件").foregroundStyle(Ink.m6)
 }else{
  Text("选中 \(m.items.count) 项，将修改 \(count) 项").foregroundStyle(Ink.m6)
 }
 Spacer()
 Button("取消"){m.close()}.buttonStyle(Chip()).keyboardShortcut(.cancelAction)
 Button("重命名"){blur();m.save()}.buttonStyle(Chip(dark:true)).disabled(count==0)
 }.padding(.horizontal,24).frame(height:54).background(.white)
 }.frame(maxWidth:.infinity,maxHeight:.infinity)
 .onGeometryChange(for:CGFloat.self){$0.size.width}action:{panelWidth=$0}
 .background(.white).foregroundStyle(m.items.isEmpty ? Ink.m10:Ink.m9).font(.system(size:13)).environment(\.colorScheme,.light)
 .overlayPreferenceValue(TipAnchor.self){anchor in
 GeometryReader{g in
 if let anchor{
 let r=g[anchor]
 VStack(spacing:-0.5){
 Text("撤销自定义名称").font(.system(size:12)).foregroundStyle(.white).fixedSize().padding(.horizontal,9).frame(height:26).background(Ink.m10,in:RoundedRectangle(cornerRadius:7))
 DownTip().fill(Ink.m10).frame(width:12,height:6)
 }.fixedSize().position(x:r.midX,y:r.minY-21).transition(.opacity)
 }
 }.animation(.easeOut(duration:0.14),value:anchor != nil).allowsHitTesting(false)
 }
 .overlay(alignment:.topLeading){
  if m.helpVisible{
   ZStack(alignment:.topLeading){
   Color.clear.contentShape(Rectangle()).onTapGesture{m.helpVisible=false}
   HelpPanel(arrowX:171).padding(.leading,16).padding(.top,3)
    .onExitCommand{m.helpVisible=false}
   }
  }
 }
 .onReceive(NotificationCenter.default.publisher(for:Notification.Name("卷卷有名失焦"))){_ in
 blur()

 }
 }
}
class PanelWindow:NSWindow{
 let regions=NSHashTable<MouseRegion.Region>.weakObjects()
 func refreshMouse(_ location:NSPoint?=nil){
 let p=location ?? mouseLocationOutsideOfEventStream
 var cursor:NSCursor?
 for r in regions.allObjects where r.window===self{
 let inside=isKeyWindow && isVisible && !isMiniaturized && !r.isHiddenOrHasHiddenAncestor && r.bounds.intersection(r.visibleRect).contains(r.convert(p,from:nil))
 if inside,let c=r.cursor{cursor=c}
 r.setInside(inside)
 }
 cursor?.set()
 }
 func restoreMouse(){
 acceptsMouseMovedEvents=true
 DispatchQueue.main.async{[weak self] in
 guard let self=self,self.isKeyWindow else{return}
 self.acceptsMouseMovedEvents=true
 self.contentView?.updateTrackingAreas()
 self.invalidateCursorRects(for:self.contentView!)
 self.refreshMouse()
 }
 }
 override func becomeKey(){super.becomeKey();restoreMouse()}
 override func deminiaturize(_ sender:Any?){super.deminiaturize(sender);restoreMouse()}
 let areas=NSHashTable<InputArea>.weakObjects()
 private var previousFrame:NSRect?
 private var resizing=false
 private func transition(to target:NSRect){
 resizing=true
 NSAnimationContext.runAnimationGroup{context in
 context.duration=0.26
 context.timingFunction=CAMediaTimingFunction(name:.easeInEaseOut)
 self.animator().setFrame(target,display:true)
 } completionHandler:{[weak self] in
 self?.resizing=false
 self?.restoreMouse()
 }
 }
 func toggleMaximized(){
 guard !resizing else{return}
 guard !styleMask.contains(.fullScreen),let visible=screen?.visibleFrame else{return}
 if let old=previousFrame,abs(frame.width-visible.width)<2,abs(frame.height-visible.height)<2{
 previousFrame=nil
 transition(to:constrainFrameRect(old,to:screen))
 }else{
 previousFrame=frame
 transition(to:visible)
 }
 }
 override func sendEvent(_ event:NSEvent){
 if Delegate.shared.m.helpVisible {
  if event.type == .keyDown && event.keyCode==53 {Delegate.shared.m.helpVisible=false;return}
  if event.type == .leftMouseDown && event.locationInWindow.y>=contentLayoutRect.maxY {
   let onHelp=toolbar?.visibleItems?.contains{item in
    guard item.itemIdentifier==Delegate.shared.titleID,let view=item.view else{return false}
    return view.bounds.divided(atDistance:26,from:.maxXEdge).slice.contains(view.convert(event.locationInWindow,from:nil))
   } ?? false
   if !onHelp {Delegate.shared.m.helpVisible=false}
  }
 }
 if event.type == .leftMouseDown && Delegate.shared.m.recording {
 let onShortcut=toolbar?.visibleItems?.contains{item in
 guard item.itemIdentifier==Delegate.shared.actionsID,let view=item.view else{return false}
 return view.bounds.divided(atDistance:TitleActions.trailing,from:.maxXEdge).remainder.contains(view.convert(event.locationInWindow,from:nil))
 } ?? false
 if !onShortcut{Delegate.shared.stop()}
 }
 if event.type == .leftMouseDown && event.clickCount==2 && event.locationInWindow.y>=contentLayoutRect.maxY && !styleMask.contains(.fullScreen){
 let p=event.locationInWindow
 let controls:[NSWindow.ButtonType]=[.closeButton,.miniaturizeButton,.zoomButton]
 let native=controls.compactMap{standardWindowButton($0)}.contains{$0.bounds.contains($0.convert(p,from:nil))}
 let action=regions.allObjects.contains{$0.window===self && $0.bounds.contains($0.convert(p,from:nil))}
 if !native && !action{toggleMaximized();return}
 }
 if event.type == .leftMouseDown,firstResponder is NSTextView,
 !areas.allObjects.contains(where:{v in v.window===self && v.bounds.intersection(v.visibleRect).contains(v.convert(event.locationInWindow,from:nil))}){
 NotificationCenter.default.post(name:Notification.Name("卷卷有名失焦"),object:self)
 makeFirstResponder(nil)
 }
 super.sendEvent(event)
 if event.type == .mouseMoved{refreshMouse(event.locationInWindow)}
 }
 override var canBecomeKey:Bool{true}
 override var canBecomeMain:Bool{true}
 override func resignKey(){super.resignKey();Delegate.shared.m.helpVisible=false;for r in regions.allObjects{r.setInside(false)};Delegate.shared.stop()}
}
@main class Delegate:NSObject,NSApplicationDelegate,NSToolbarDelegate,NSWindowDelegate{
 let titleID=NSToolbarItem.Identifier("卷卷有名标题")
 let actionsID=NSToolbarItem.Identifier("卷卷有名操作")
 func toolbarAllowedItemIdentifiers(_ toolbar:NSToolbar)->[NSToolbarItem.Identifier]{[titleID,.flexibleSpace,actionsID]}
 func toolbarDefaultItemIdentifiers(_ toolbar:NSToolbar)->[NSToolbarItem.Identifier]{toolbarAllowedItemIdentifiers(toolbar)}
 func toolbar(_ toolbar:NSToolbar,itemForItemIdentifier id:NSToolbarItem.Identifier,willBeInsertedIntoToolbar flag:Bool)->NSToolbarItem?{
 let item=NSToolbarItem(itemIdentifier:id)
 item.autovalidates=false
 if id==titleID{item.view=NSHostingView(rootView:TitleGroup(m:m).fixedSize())}
 else if id==actionsID{item.view=NSHostingView(rootView:TitleActions(m:m).padding(.trailing,TitleActions.trailing).fixedSize())}
 else{return nil}
 return item
 }
 func applicationShouldTerminateAfterLastWindowClosed(_ sender:NSApplication)->Bool{true}
 func windowWillClose(_ notification:Notification){
 stop()
 m.resetSelection();m.pattern="{升序}";m.find="";m.start="1"
 }

 static let shared=Delegate()
 let m=Model()
 var w:NSWindow!
 var key:EventHotKeyRef?
 static func main(){
 let app=NSApplication.shared
 app.setActivationPolicy(.regular);app.delegate=shared;app.run()
 }
 func applicationDidFinishLaunching(_ note:Notification){
 let bar=NSMenu()
 let app=bar.addItem(withTitle:"卷卷有名",action:nil,keyEquivalent:"")
 app.submenu=NSMenu();app.submenu?.addItem(withTitle:"退出卷卷有名",action:#selector(NSApplication.terminate(_:)),keyEquivalent:"q")
 let edit=bar.addItem(withTitle:"编辑",action:nil,keyEquivalent:"")
 edit.submenu=NSMenu(title:"编辑")
 for (t,a,k) in [("撤销","undo:","z"),("剪切","cut:","x"),("复制","copy:","c"),("粘贴","paste:","v"),("全选","selectAll:","a")]{edit.submenu?.addItem(withTitle:t,action:NSSelectorFromString(a),keyEquivalent:k)}
 NSApp.mainMenu=bar
 w=PanelWindow(contentRect:NSMakeRect(0,0,700,550),styleMask:[.titled,.closable,.resizable,.miniaturizable],backing:.buffered,defer:false)
 w.titlebarAppearsTransparent=true;w.titlebarSeparatorStyle = .none;w.title="卷卷有名";w.titleVisibility = .hidden;w.toolbarStyle = .unified
 w.collectionBehavior.insert(.fullScreenPrimary)
 w.delegate=self
 let toolbar=NSToolbar(identifier:"卷卷有名工具栏")
 toolbar.delegate=self;toolbar.displayMode = .iconOnly;toolbar.allowsUserCustomization=false
 w.toolbar=toolbar
 w.backgroundColor = .white;w.hasShadow=true;w.isReleasedWhenClosed=false;w.appearance=NSAppearance(named:.aqua)
 let host=NSHostingView(rootView:Screen(m:m).padding(.top,-2).frame(minWidth:600,minHeight:448))
 host.sizingOptions=[.minSize]
 w.contentView=host

 w.setFrame(NSRect(x:0,y:0,width:700,height:550),display:false)
 w.center()
 w.initialFirstResponder=nil
 w.acceptsMouseMovedEvents=true
 let windowMenu=bar.addItem(withTitle:"窗口",action:nil,keyEquivalent:"")
 windowMenu.submenu=NSMenu(title:"窗口")
 windowMenu.submenu?.addItem(withTitle:"关闭窗口",action:#selector(NSWindow.performClose(_:)),keyEquivalent:"w")
 let full=windowMenu.submenu?.addItem(withTitle:"切换全屏",action:#selector(NSWindow.toggleFullScreen(_:)),keyEquivalent:"f")
 full?.keyEquivalentModifierMask=[.command,.control]
 windowMenu.submenu?.insertItem(withTitle:"最小化",action:#selector(NSWindow.miniaturize(_:)),keyEquivalent:"m",at:0)
 var spec=EventTypeSpec(eventClass:OSType(kEventClassKeyboard),eventKind:UInt32(kEventHotKeyPressed))
 InstallEventHandler(GetApplicationEventTarget(),{_,_,_ in DispatchQueue.main.async{Delegate.shared.show()};return noErr},1,&spec,nil,nil)
 startWatchingFinder()
 let d=UserDefaults.standard
 let saved=d.array(forKey:"combo") as? [Int] ?? []
 let initial=[Int(kVK_ANSI_R),cmdKey]
 let migrate=saved.count != 2 || (saved == [Int(kVK_ANSI_R),controlKey|optionKey] && !d.bool(forKey:"usesNewDefaults"))
 let combo=migrate ? initial:saved
 let title=migrate ? "⌘R":(d.string(forKey:"comboLabel") ?? "⌘R")
 if bind(UInt32(combo[0]),UInt32(combo[1]),title){d.set(true,forKey:"usesNewDefaults")}
 show()
 }
 var monitor:Any?
 func bind(_ code:UInt32,_ mods:UInt32,_ title:String)->Bool{
 var next:EventHotKeyRef?
 guard RegisterEventHotKey(code,mods,EventHotKeyID(signature:0x524e4d45,id:1),GetApplicationEventTarget(),0,&next)==noErr else{return false}
 if let k=key{UnregisterEventHotKey(k)}
 key=next;m.shortcut=title
 UserDefaults.standard.set([Int(code),Int(mods)],forKey:"combo")
 UserDefaults.standard.set(title,forKey:"comboLabel")
 return true
 }
 func stop(){
 if let t=monitor{NSEvent.removeMonitor(t)}
 monitor=nil;m.recording=false
 }
 func record(){
 if monitor != nil {stop();return}
 m.recording=true
 monitor=NSEvent.addLocalMonitorForEvents(matching:.keyDown){[self] e in
 if e.keyCode==53 {stop();return nil}
 let f=e.modifierFlags
 var mods:UInt32=0,label=""
 for (flag,mod,glyph) in [(NSEvent.ModifierFlags.control,controlKey,"⌃"),(.option,optionKey,"⌥"),(.shift,shiftKey,"⇧"),(.command,cmdKey,"⌘")] where f.contains(flag){mods |= UInt32(mod);label+=glyph}
 guard !f.intersection([.command,.control,.option]).isEmpty,let c=e.charactersIgnoringModifiers?.uppercased(),c.count==1,"ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789".contains(c) else{NSSound.beep();return nil}
 stop()
 if !bind(UInt32(e.keyCode),mods,label+c){
 let a=NSAlert();a.messageText="快捷键已被占用，请换一个组合";a.runModal()
 }
 return nil
 }
 }
 private var finderMouse:Any?
 private var pendingRead:DispatchWorkItem?
 private var checkOnReturn=false
 private var canSync:Bool{
  w?.isVisible==true && !w.isMiniaturized && !NSApp.isHidden && NSApp.modalWindow==nil && !m.recording
 }
 private func startWatchingFinder(){
  finderMouse=NSEvent.addGlobalMonitorForEvents(matching:.leftMouseUp){[weak self] _ in
   guard NSWorkspace.shared.frontmostApplication?.bundleIdentifier=="com.apple.finder" else{return}
   self?.scheduleRead()
  }
 }
 private func scheduleRead(){
  pendingRead?.cancel()
  guard canSync else{return}
  let task=DispatchWorkItem{[weak self] in
   guard let self,self.canSync else{return}
   self.pendingRead=nil
   self.m.load(automatic:true)
  }
  pendingRead=task
  DispatchQueue.main.asyncAfter(deadline:.now()+0.12,execute:task)
 }
 func applicationDidResignActive(_ notification:Notification){
  checkOnReturn=w?.isVisible==true
 }
 func applicationDidBecomeActive(_ notification:Notification){
  guard checkOnReturn else{return}
  checkOnReturn=false
  pendingRead?.cancel()
  if canSync{m.load(automatic:true)}
 }
 func windowWillResize(_ sender:NSWindow,to size:NSSize)->NSSize{
  NSSize(width:max(600,size.width),height:max(500,size.height))
 }
 func windowDidDeminiaturize(_ notification:Notification){scheduleRead()}
 func show(){
 checkOnReturn=false
 pendingRead?.cancel()
 let minimized=w.isMiniaturized
 NSApp.unhide(nil)
 NSApp.activate(ignoringOtherApps:true)
 if minimized{w.deminiaturize(nil)}
 w.makeKeyAndOrderFront(nil)

 (w as? PanelWindow)?.restoreMouse()
 if !minimized{m.load()}
 w.makeFirstResponder(nil)
 DispatchQueue.main.async{[weak self] in
  self?.w?.minSize=NSSize(width:600,height:500)
  self?.w?.makeFirstResponder(nil)
  NotificationCenter.default.post(name:Notification.Name("卷卷有名失焦"),object:nil)
 }
 }
 func applicationShouldHandleReopen(_ sender:NSApplication,hasVisibleWindows flag:Bool)->Bool{if w != nil{show()};return false}
}
