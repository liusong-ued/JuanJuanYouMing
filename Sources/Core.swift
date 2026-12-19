import Cocoa
func systemErrorText(_ text:String)->String {
 text.replacingOccurrences(of:#"[。.]+(?=\s*$)"#,with:"",options:.regularExpression)
}
struct Problem: LocalizedError {
 let msg:String
 init(_ s:String){msg=s}
 var errorDescription:String? {msg}
}
struct Icon {let file:URL; var x:Int; var y:Int; let id:ino_t; var size:Int=64; var folder=false; var free=false; var list=false; var fallback=false; var view="unknown"
 var ext:String {folder || file.pathExtension.isEmpty ? "" : "."+file.pathExtension}
 var stem:String {String(file.lastPathComponent.dropLast(ext.count))}
}
func identity(_ url:URL)throws->ino_t {
 var st=stat()
 guard lstat(url.path,&st)==0, [S_IFREG,S_IFDIR].contains(st.st_mode & S_IFMT) else {throw Problem("仅支持普通文件和文件夹，请检查 "+url.lastPathComponent)}
 return st.st_ino
}
func readIcons(_ paths:[String]) throws -> [Icon] {
 let source="""
 tell application "Finder"
 set chosen to selection
 if (count chosen) is 0 then return {}
 set modeName to "unknown"
 set freeLayout to false
 set iconWidth to 64
 try
 set v to current view of front Finder window
 if v is icon view then
 set modeName to "icon"
 set opts to icon view options of front Finder window
 set iconWidth to icon size of opts
 set ar to arrangement of opts
 set freeLayout to (ar is (not arranged) or ar is snap to grid)
 else if v is list view then
 set modeName to "list"
 else if v is column view then
 set modeName to "column"
 else
 set modeName to "gallery"
 end if
 end try
 set isList to (modeName is "list" or modeName is "column")
 set resultList to {modeName, iconWidth}
 repeat with f in chosen
  if class of f is alias file then error "请移除替身"
 set p to {-32768,-32768}
 if modeName is "icon" then
 try
 set xy to position of f
 set p to {(item 1 of xy) as integer,(item 2 of xy) as integer}
 end try
 end if
  set end of resultList to {POSIX path of (f as alias), item 1 of p, item 2 of p,freeLayout,isList}
 end repeat
 return resultList
 end tell
 """
 var error:NSDictionary?
 let list=NSAppleScript(source:source)!.executeAndReturnError(&error)
 if let err=error {
  let detail=(err["NSAppleScriptErrorMessage"] as? String ?? err.description).replacingOccurrences(of:"Rename",with:"卷卷有名")
  switch (err["NSAppleScriptErrorNumber"] as? NSNumber)?.intValue {
  case -1743: throw Problem("请在系统设置 → 隐私与安全性 → 自动化 → 卷卷有名中允许访问访达")
  case -1712: throw Problem("访达响应超时，请稍后重新选择文件")
  case -1728,-43: throw Problem("文件位置已变化，请在访达中重新选择")
  default: throw Problem(systemErrorText(detail))
  }
 }
 return try decodeSelection(list)
}
func decodeSelection(_ list:NSAppleEventDescriptor)throws->[Icon]{
 if list.numberOfItems==0{return []}
 guard list.numberOfItems>2,let view=list.atIndex(1)?.stringValue else {throw Problem("未读取到文件，请在访达中重新选择")}
 var icons=[Icon](),seen=Set<String>(),paths=Set<String>(),fallback=false
 for i in 3...list.numberOfItems {
  guard let row=list.atIndex(i),let path=row.atIndex(1)?.stringValue,!path.isEmpty,paths.insert(path).inserted else {throw Problem("选区有变化，请在访达中重新选择")}
  let x=row.atIndex(2)?.int32Value ?? -32768,y=row.atIndex(3)?.int32Value ?? -32768
  if (x == -1 && y == -1) || x == -32768 || y == -32768 || !seen.insert("\(x),\(y)").inserted {fallback=true}
  let u=URL(fileURLWithPath:path)
  if let first=icons.first, u.deletingLastPathComponent().path != first.file.deletingLastPathComponent().path {throw Problem("请只选择同一文件夹下的项目")}
  icons.append(Icon(file:u,x:Int(x),y:Int(y),id:try identity(u),size:Int(list.atIndex(2)?.int32Value ?? 64),folder:u.hasDirectoryPath,free:row.atIndex(4)?.booleanValue ?? false,list:row.atIndex(5)?.booleanValue ?? false,view:view))
 }
 if fallback {
 for index in icons.indices {icons[index].fallback=true; icons[index].free=false}
 }
 return icons
}
typealias Change=(icon:Icon,to:URL)
func sortIcons(_ icons:[Icon])->[Icon] {
 if icons.first?.list==true{return icons}
 if icons.first?.fallback==true{return icons}
 var lines=[[Icon]]()
 for item in icons.sorted(by:{$0.y<$1.y}) {
  if let line=lines.last,let first=line.first,let prev=line.last,item.y-prev.y <= max(16,item.size*2/3),item.y-first.y <= max(22,item.size) {lines[lines.count-1].append(item)}
  else {lines.append([item])}
 }
 let ordered=lines.flatMap{$0.sorted{($0.x,$0.y)<($1.x,$1.y)}}
 return ordered
}
func numbered(_ s:String)->Bool{s.contains("{升序}") || s.contains("{降序}")}
func generate(_ icons:[Icon],_ find:String,_ pattern:String,_ start:Int)->[String] {
 return icons.enumerated().map { i,item in
 let match=find.isEmpty ? item.stem : find
 let re=try! NSRegularExpression(pattern:"[{](原名|匹配|升序|降序)[}]")
 let expanded=NSMutableString(string:pattern)
 for m in re.matches(in:pattern,range:NSRange(location:0,length:expanded.length)).reversed(){
 let token=expanded.substring(with:m.range)
 expanded.replaceCharacters(in:m.range,with:token=="{升序}" ? String(start+i) : token=="{降序}" ? String(start+icons.count-1-i) : token=="{原名}" ? item.stem : match)
 }
 return find.isEmpty ? (expanded as String)+item.ext : item.file.lastPathComponent.replacingOccurrences(of:find,with:expanded as String,options:.literal)
 }
}
func plan(_ ordered:[Icon],_ drafts:[String]) throws->[Change] {
 var names=Set<String>()
 return try ordered.enumerated().map{ i,item in
 let file=item.file,core=drafts[i],name=core
  guard !core.isEmpty,!name.hasPrefix("."),!name.contains("/"),!name.contains(":"),name.utf8.count<=255,name.rangeOfCharacter(from:.controlCharacters)==nil else {throw Problem("名称为空、过长、以点开头或含有无效字符")}
  guard names.insert(name.lowercased()).inserted else {throw Problem("生成了重复名称："+name)}
  return (item,file.deletingLastPathComponent().appendingPathComponent(name,isDirectory:item.folder))
 }
}
func check(_ changes:[Change])throws {
 let sources=Dictionary(grouping:changes,by:{$0.icon.id})
 for c in changes {
  guard try identity(c.icon.file)==c.icon.id else {throw Problem("文件已变化，请重新选择")}
  var s=stat()
  if lstat(c.to.path,&s)==0, sources[s.st_ino]?.contains(where:{$0.icon.file.path.lowercased()==c.to.path.lowercased()}) != true {throw Problem("选区外已有同名文件："+c.to.lastPathComponent)}
 }
}
func move(_ a:URL,_ b:URL)throws {
 if renamex_np(a.path,b.path,UInt32(RENAME_EXCL)) != 0 {let e=errno; throw Problem(a.lastPathComponent+" → "+b.lastPathComponent+"\n"+systemErrorText(String(cString:strerror(e))))}
}
func apply(_ changes:[Change])throws {
 try check(changes)
 var history=[(URL,URL)](),pending=[(URL,URL)]()
 do {
  for c in changes where c.icon.file.path != c.to.path {
   let a=c.icon.file,t=a.deletingLastPathComponent().appendingPathComponent("卷卷有名-"+UUID().uuidString)
   var statbuf=stat()
   if lstat(c.to.path,&statbuf) != 0 && errno==ENOENT {try move(a,c.to);history.append((a,c.to));continue}
   try move(a,t);history.append((a,t));pending.append((t,c.to))
  }
  for (t,b) in pending {try move(t,b);history.append((t,b))}
 } catch {
  var failures=[String]()
  for (a,b) in history.reversed(){do{try move(b,a)}catch{failures.append(error.localizedDescription)}}
  throw Problem(error.localizedDescription+(failures.isEmpty ? "\n已恢复原名" : "\n以下操作未能恢复，请检查文件夹：\n"+failures.joined(separator:"\n")))
 }
}
func restore(_ changes:[Change]) -> Bool {
 let rows=changes.filter{$0.icon.free && $0.icon.file.path != $0.to.path}
 guard let first=rows.first else{return true}
 func quoted(_ s:String)->String{"\""+s.replacingOccurrences(of:"\\",with:"\\\\").replacingOccurrences(of:"\"",with:"\\\"")+"\""}
 let data=rows.map{"{"+quoted($0.to.path)+",\($0.icon.x),\($0.icon.y)}"}.joined(separator:",")
 let src="""
 set pairs to {\(data)}
 set parentDir to POSIX file \(quoted(first.to.deletingLastPathComponent().path)) as alias
 tell application "Finder"
 repeat with passIndex from 1 to 3
 delay 0.23
 if (target of front Finder window as alias) is not parentDir then return false
 if current view of front Finder window is not icon view then return false
 set ar to arrangement of icon view options of front Finder window
 if not (ar is (not arranged) or ar is snap to grid) then return false
 set stable to true
 repeat with rowInfo in pairs
 try
 set fp to item 1 of rowInfo
 set obj to (POSIX file fp as alias)
 set xy to {item 2 of rowInfo, item 3 of rowInfo}
 if (position of obj) is not xy then
 set stable to false
 set position of obj to xy
 end if
 on error
 set stable to false
 end try
 end repeat
 if stable and passIndex > 1 then return true
 end repeat
 return stable
 end tell
 """
 var err:NSDictionary?
 return NSAppleScript(source:src)?.executeAndReturnError(&err).booleanValue ?? false
}

import ApplicationServices
func visualOrder(_ icons:[Icon],_ points:[URL:CGPoint])->[Icon]?{
 guard !icons.isEmpty,icons.allSatisfy({points[$0.file] != nil}) else{return nil}
 let list=icons[0].list
 var seen=Set<String>()
 var located=[Icon]()
 for var item in icons{
 let p=points[item.file]!
 guard p.x.isFinite,p.y.isFinite,abs(p.x)<10000000,abs(p.y)<10000000,p.x != -32768,p.y != -32768 else{return nil}
 let x=Int(p.x.rounded()),y=Int(p.y.rounded())
 guard seen.insert("\(list ? 0:x),\(y)").inserted else{return nil}
 item.x=x;item.y=y;item.free=false;item.fallback=false
 located.append(item)
 }
 return list ? located.sorted{$0.y<$1.y}:sortIcons(located)
}
func finderLayout(_ icons:[Icon])->[Icon]?{
 guard AXIsProcessTrusted(),let pid=NSRunningApplication.runningApplications(withBundleIdentifier:"com.apple.finder").first?.processIdentifier else{return nil}
 let app=AXUIElementCreateApplication(pid)
 func attr(_ element:AXUIElement,_ key:String)->CFTypeRef?{
 var result:CFTypeRef?
 guard AXUIElementCopyAttributeValue(element,key as CFString,&result) == .success else{return nil}
 return result
 }
 guard let window=attr(app,"AXFocusedWindow") ?? attr(app,"AXMainWindow"),CFGetTypeID(window)==AXUIElementGetTypeID() else{return nil}
 var labels=[String:Set<URL>](),paths=[String:URL]()
 for icon in icons{
 let f=icon.file
 paths[f.path]=f
 for name in [f.lastPathComponent,FileManager.default.displayName(atPath:f.path),icon.stem]{labels[name,default:[]].insert(f)}
 }
 func point(_ el:AXUIElement)->CGPoint?{
 guard let v=attr(el,"AXPosition"),CFGetTypeID(v)==AXValueGetTypeID() else{return nil}
 var p=CGPoint.zero
 return AXValueGetValue(v as! AXValue,.cgPoint,&p) ? p:nil
 }
 var points=[URL:CGPoint]()
 var visited=Set<AXUIElement>()
 let deadline=Date().addingTimeInterval(3)
 func visit(_ el:AXUIElement,_ depth:Int,_ selected:Bool,_ row:CGPoint?){
 guard depth<18,points.count<icons.count,Date()<deadline,visited.insert(el).inserted else{return}
 let role=attr(el,"AXRole") as? String ?? ""
 if ["AXToolbar","AXButton","AXScrollBar","AXSplitter","AXMenuBar","AXPopUpButton"].contains(role){return}
 let active=selected || (attr(el,"AXSelected") as? Bool == true)
 let origin=role=="AXRow" ? point(el):row
 if active || ["AXImage","AXStaticText","AXTextField","AXCell","AXGroup","AXRow","AXIcon"].contains(role){
 var match:URL?
 let link=attr(el,"AXURL")
 if let u=link as? URL {match=paths[u.path]}
 else if let str=link as? String {match=paths[str] ?? URL(string:str).flatMap{paths[$0.path]}}
 if match==nil && active {
 for key in ["AXTitle","AXValue","AXDescription","AXFilename"]{
 if let name=attr(el,key) as? String,let files=labels[name],files.count==1 {match=files.first;break}
 }
 }
 if let f=match,let p=origin ?? point(el){points[f]=p;return}
 }
 if !active {
 for key in ["AXSelectedRows","AXSelectedChildren","AXSelectedCells"]{
 if let nodes=attr(el,key) as? [AXUIElement]{
 for child in nodes{visit(child,depth+1,true,nil)}
 }
 }
 }
 if points.count==icons.count{return}
 if let children=attr(el,"AXChildren") as? [AXUIElement]{
 for child in children{visit(child,depth+1,active,origin);if Date()>=deadline || points.count==icons.count{break}}
 }
 }
 visit(window as! AXUIElement,0,false,nil)
 return visualOrder(icons,points)
}
func orderedSelection(_ icons:[Icon])->[Icon]{
 guard let first=icons.first else{return []}
 if icons.count==1 {var only=first;only.fallback=false;return [only]}
 if first.free && !first.fallback && !first.list{return sortIcons(icons)}
 if let ordered=finderLayout(icons){return ordered}
 if !first.fallback && !first.list{return sortIcons(icons)}
 return icons.map{var i=$0;i.fallback=true;return i}
}
