--[[
LEF v1.0 — каркас команд для Don't Starve Together (Local-консоль, мобильная версия)

КАК ДОБАВИТЬ СВОЮ КОМАНДУ (в консоли или в файле-модуле по ссылке):
  LEF.register{
    id="myid", name="Название", tab="Вкладка", desc="Описание", short="Кнопка",
    default={keys={"DPAD_UP","LB"},mode="press"},          -- не обязательно
    params={{id="X",name="Параметр",def=5,min=1,max=20,step=1}},  -- не обязательно
    run=function(phase,ctx) ... end,
  }
  phase: "fire" (нажатие или клик), "start" и "end" (начало и конец зажатия)
  ctx.param("X"), ctx.say("текст"), ctx.player
  Несколько действий у одной команды (клик — одно, зажатие — другое):
    actions={
      {id="a",name="Клик",modes={"click"},run=function(ph,ctx) ... end},
      {id="b",name="Зажатие",modes={"hold"},run=function(ph,ctx) ... end},
    }
  Кнопки: A B X Y LB RB LT RT LS RS START SELECT DPAD_UP DPAD_DOWN DPAD_LEFT DPAD_RIGHT
  touch=false — у команды не будет экранной кнопки.
  Модуль по ссылке: LEF.addModule('https://...')  (файл вызывает LEF.register)
]]

local old=rawget(_G,"LEF")
if old and old.shutdown then pcall(old.shutdown) end

local function say(s) Networking_SystemMessage("LEF: "..tostring(s):sub(1,220)) end

if not rawget(_G,"ThePlayer") or not ThePlayer.HUD then
  say("зайди в мир, включи Local-консоль и запусти снова")
  return
end

local Screen=require("widgets/screen")
local Widget=require("widgets/widget")
local Image=require("widgets/image")
local Text=require("widgets/text")
local ImageButton=require("widgets/imagebutton")
local json=require("json")

local LEF={ver="1.0",cmds={},byid={},tabs={},rt={},logver=0}
rawset(_G,"LEF",LEF)
LEF.say=say

local GST=rawget(_G,"GetStaticTime")
local function now() if GST then return GST() end return GetTime() end

-- ===================== настройки и сохранение =====================
local function defcfg()
  return {bind={},param={},touch={},pos={},size={},btnmap={},hold=.35,alpha=.85,menubtn=true,modules={},step=10,calv=2}
end
LEF.cfg=defcfg()
local CFGFILE="lef_cfg"

function LEF.save()
  local ok,s=pcall(json.encode,LEF.cfg)
  if ok and type(s)=="string" then TheSim:SetPersistentString(CFGFILE,s,false)
  else say("не сохранилось: "..tostring(s)) end
end

function LEF.loadcfg(cb)
  TheSim:GetPersistentString(CFGFILE,function(ok,s)
    if ok and type(s)=="string" then
      local ok2,t=pcall(json.decode,s)
      if ok2 and type(t)=="table" then
        if t.calv~=2 then t.btnmap={} t.calv=2 LEF.calreset=true end
        local d=defcfg()
        for k,v in pairs(t) do d[k]=v end
        LEF.cfg=d
      end
    end
    cb()
  end)
end

-- ===================== утилиты интерфейса =====================
local COL={idle={.2,.28,.3,1},on={.3,.62,.38,1},sel={.85,.65,.2,1},btn={.19,.27,.28,1},bad={.5,.24,.28,1},dim={.12,.17,.18,1},bound={.24,.42,.37,1}}

local function ucut(s,n)
  local out,cnt={},0
  for ch in tostring(s):gmatch("[%z\1-\127\194-\244][\128-\191]*") do
    cnt=cnt+1
    if cnt>n then break end
    out[#out+1]=ch
  end
  return table.concat(out)
end

local function rect(p,x,y,w,h,r,g,b,a)
  local im=p:AddChild(Image("images/global.xml","square.tex"))
  im:SetPosition(x,y,0) im:ScaleToSize(w,h) im:SetTint(r,g,b,a or 1) im:SetClickable(false)
  return im
end

local function ulen(s)
  local n=0
  for _ in tostring(s):gmatch("[%z\1-\127\194-\244][\128-\191]*") do n=n+1 end
  return n
end

local function fitsize(str,w,size)
  local n=ulen(str or "")
  if n==0 or not w then return size end
  if n*size*.58<=w then return size end
  return math.max(11,math.floor(w/(n*.58)))
end

local function setfit(t,str)
  t:SetString(str)
  if t.fw and t.SetSize then t:SetSize(fitsize(str,t.fw,t.fs)) end
end

local function txt(p,x,y,size,str,col,w)
  local t=p:AddChild(Text(CHATFONT,fitsize(str,w,size),str or ""))
  if w then t.fw=w t.fs=size end
  t:SetPosition(x,y,0) t:SetClickable(false)
  if col then t:SetColour(col[1],col[2],col[3],col[4] or 1) end
  return t
end

local function ltxt(p,left,y,w,size,str,col)
  local t=txt(p,left+w/2,y,size,str,col,w)
  t:SetRegionSize(w,size+10) t:SetHAlign(ANCHOR_LEFT)
  return t
end

local function mkbtn(p,x,y,w,h,label,fn,col,fs)
  local b=p:AddChild(ImageButton("images/global.xml","square.tex","square.tex","square.tex"))
  b:SetPosition(x,y,0)
  b.scale_on_focus=false b.move_on_click=false
  if b.ForceImageSize then b:ForceImageSize(w,h) else b.image:ScaleToSize(w,h) end
  if b.SetFocusScale then b:SetFocusScale(1,1,1) end
  if b.ForceImageSize then b:ForceImageSize(w,h) else b.image:ScaleToSize(w,h) end
  local c=col or COL.btn
  b.image:SetTint(c[1],c[2],c[3],c[4] or 1)
  local t=b:AddChild(Text(CHATFONT,fitsize(label or "",w-12,fs or 24),label or ""))
  t:SetClickable(false)
  b:SetOnClick(function()
    if LEF.learnTap then pcall(LEF.learnTap) end
    local ok,e=pcall(fn)
    if not ok then say(tostring(e)) end
  end)
  return b,t
end

-- ===================== кнопки геймпада =====================
-- координаты по фото контроллера (1080x900): x,y — центр, w,h — размер
local BTNS={
  {id="LT",lb="LT",x=310,y=-15,w=200,h=55},
  {id="RT",lb="RT",x=770,y=-15,w=200,h=55},
  {id="LB",lb="LB",x=310,y=80,w=220,h=78},
  {id="RB",lb="RB",x=770,y=80,w=220,h=78},
  {id="LS",lb="LS",x=318,y=352,w=172,h=172},
  {id="RS",lb="RS",x=657,y=541,w=172,h=172},
  {id="SELECT",lb="Sel",x=472,y=268,w=96,h=46},
  {id="START",lb="Menu",x=609,y=268,w=96,h=46},
  {id="Y",lb="Y",x=792,y=271,w=82,h=82},
  {id="X",lb="X",x=708,y=355,w=82,h=82},
  {id="B",lb="B",x=876,y=355,w=82,h=82},
  {id="A",lb="A",x=792,y=439,w=82,h=82},
  {id="DPAD_UP",lb="Up",x=407,y=497,w=58,h=58},
  {id="DPAD_DOWN",lb="Dn",x=407,y=609,w=58,h=58},
  {id="DPAD_LEFT",lb="Lf",x=351,y=553,w=58,h=58},
  {id="DPAD_RIGHT",lb="Rt",x=463,y=553,w=58,h=58},
}
-- имена контролов, известные заранее (DPAD_UP, LB, RB, Y проверены; остальные — по аналогии)
local DEFNAMES={
  DPAD_UP={"CONTROL_PRESET_DPAD_UP","CONTROL_FOCUS_UP"},
  DPAD_DOWN={"CONTROL_PRESET_DPAD_DOWN","CONTROL_FOCUS_DOWN"},
  DPAD_LEFT={"CONTROL_PRESET_DPAD_LEFT","CONTROL_FOCUS_LEFT"},
  DPAD_RIGHT={"CONTROL_PRESET_DPAD_RIGHT","CONTROL_FOCUS_RIGHT"},
  LB={"CONTROL_ROTATE_LEFT","CONTROL_SCROLLBACK"},
  RB={"CONTROL_ROTATE_RIGHT","CONTROL_SCROLLFWD"},
  Y={"CONTROL_INVENTORY_EXAMINE"},
}
local NAME={DPAD_UP="Вверх",DPAD_DOWN="Вниз",DPAD_LEFT="Влево",DPAD_RIGHT="Вправо",SELECT="Select",START="Menu"}
local MODEN={press="Нажатие",click="Клик",hold="Зажатие"}

local codemap,names={}, {}
local RAW,tapcodes={}, {}
local view,ctlstate,bcount,down={}, {}, {}, {}
local sess,capture=nil,nil

local function buildNames()
  if next(names) then return end
  for k,v in pairs(_G) do
    if type(k)=="string" and type(v)=="number" and k:find("^CONTROL_") then
      local t=names[v]
      if not t then t={} names[v]=t end
      t[#t+1]=k
    end
  end
  for _,t in pairs(names) do table.sort(t) end
end

local function istap(c)
  if tapcodes[c] then return true end
  local t=names[c]
  if t then
    for _,n in ipairs(t) do
      if n=="CONTROL_PRIMARY" or n=="CONTROL_SECONDARY" then return true end
    end
  end
  return false
end

local function buildMap()
  codemap={}
  for _,b in ipairs(BTNS) do
    local m=LEF.cfg.btnmap[b.id]
    if type(m)=="table" then
      for _,c in ipairs(m) do if not istap(c) then codemap[c]=b.id end end
    end
  end
  for _,b in ipairs(BTNS) do
    local m=LEF.cfg.btnmap[b.id]
    if not (type(m)=="table" and #m>0) then
      local t=DEFNAMES[b.id]
      if t then
        for _,n in ipairs(t) do
          local c=rawget(_G,n)
          if type(c)=="number" and not codemap[c] and not istap(c) then codemap[c]=b.id end
        end
      end
    end
  end
end
LEF.buildMap=buildMap

local function nm(c)
  local t=names[c]
  if t then return (t[1]:gsub("^CONTROL_","")) end
  return "#"..tostring(c)
end

local NOISE_EXACT={CONTROL_INVENTORY_UP=1,CONTROL_INVENTORY_DOWN=1,CONTROL_INVENTORY_LEFT=1,CONTROL_INVENTORY_RIGHT=1,CONTROL_PRIMARY=1,CONTROL_SECONDARY=1}
local function isnoise(c)
  local t=names[c]
  if not t then return false end
  for _,n in ipairs(t) do
    if not (NOISE_EXACT[n] or n:find("STICK") or n:find("^CONTROL_MOVE_")) then return false end
  end
  return true
end

-- журнал нажатий для тестера
local LOG={}
local function addlog(c,d,b)
  local t=names[c]
  local s
  if t then
    local u={}
    for i=1,math.min(2,#t) do u[#u+1]=(t[i]:gsub("^CONTROL_","")) end
    s=table.concat(u,"/")
    if #t>2 then s=s.."+" end
  else
    s="#"..tostring(c)
  end
  table.insert(LOG,1,{d=d,b=b,s=s})
  while #LOG>9 do table.remove(LOG) end
  LEF.logver=LEF.logver+1
end

-- ===================== захват кнопок (назначение и калибровка) =====================
local function startCapture(kind,cb)
  if capture then
    local o=capture
    capture=nil
    pcall(o.cb,o,false)
  end
  capture={kind=kind,cb=cb,t0=now(),keys={},seen={},codes={},cs={},counted={},held=0}
end

local function capCancel()
  local cp=capture
  if cp then
    capture=nil
    pcall(cp.cb,cp,false)
  end
end

local function capHandle(c,d)
  local cp=capture
  if d then
    if isnoise(c) then return false end
    if cp.kind=="bind" then
      local b=codemap[c]
      if not b then
        if not cp.warned then
          cp.warned=true
          if LEF.capMsg then LEF.capMsg("Не распознано: "..nm(c).." — откалибруй на вкладке «Геймпад»") end
        end
        return true
      end
      cp.counted[c]=true cp.held=cp.held+1
      if not cp.seen[b] then cp.seen[b]=true cp.keys[#cp.keys+1]=b end
    else
      local t=now()
      cp.first=cp.first or t
      cp.counted[c]=true cp.held=cp.held+1
      if t-cp.first<.15 and not cp.cs[c] then cp.cs[c]=true cp.codes[#cp.codes+1]=c end
    end
    return true
  end
  if cp.counted[c] then
    cp.counted[c]=nil
    cp.held=cp.held-1
    if cp.held<=0 then
      capture=nil
      pcall(cp.cb,cp,true)
    end
    return true
  end
  return false
end

-- ===================== движок привязок =====================
function LEF.binding(a)
  local b=LEF.cfg.bind[a.key]
  if b==nil then b=a.default end
  return b
end

function LEF.param(c,k)
  local v=LEF.cfg.param[c.id.."."..k]
  if type(v)=="number" then return v end
  for _,p in ipairs(c.params or {}) do
    if p.id==k then return p.def end
  end
end

function LEF.rebuildRT()
  local rt={}
  for _,c in ipairs(LEF.cmds) do
    for _,a in ipairs(c.actions) do
      local b=LEF.binding(a)
      if b and type(b.keys)=="table" and #b.keys>0 then
        rt[#rt+1]={cmd=c,act=a,keys=b.keys,mode=b.mode or "press",plus=b.plus and true or false,prio=(b.plus and 0 or 100)+#b.keys}
      end
    end
  end
  LEF.rt=rt
end

local function dn() local n=0 for _ in pairs(down) do n=n+1 end return n end

local function match(x)
  for _,k in ipairs(x.keys) do
    if not down[k] then return false end
  end
  local n=dn()
  if x.plus then return n>#x.keys end
  return n==#x.keys
end

local function best(mode)
  local r
  for _,x in ipairs(LEF.rt or {}) do
    if x.mode==mode and match(x) and (not r or x.prio>r.prio) then r=x end
  end
  return r
end

local function ctxfor(c)
  return {player=ThePlayer,say=say,cmd=c,param=function(k) return LEF.param(c,k) end}
end

local function run(x,ph)
  local f=x.act.run
  if not f then return end
  local ok,e=pcall(f,ph,ctxfor(x.cmd))
  if not ok then say(x.cmd.id.."/"..x.act.id..": "..tostring(e)) end
end

local E={}
function E.down(b)
  sess=sess or {}
  if sess.holding then return end
  sess.grow=now() sess.consumed=false sess.upseen=false
  local x=best("press")
  if x then sess.consumed=true run(x,"fire") end
end
function E.up(b)
  if not sess then return end
  if sess.holding then
    local h=sess.holding
    sess.holding=nil sess.consumed=true sess.upseen=true
    run(h,"end")
    return
  end
  if sess.upseen then return end
  sess.upseen=true
  if sess.consumed then return end
  local x=best("click")
  if x and now()-sess.grow<(LEF.cfg.hold or .35) then
    sess.consumed=true
    run(x,"fire")
  end
end
function E.tick()
  if capture and now()-capture.t0>15 and capture.held==0 then capCancel() end
  if not sess or sess.consumed or sess.holding or not sess.grow then return end
  local x=best("hold")
  if x and now()-sess.grow>=(LEF.cfg.hold or .35) then
    sess.consumed=true sess.holding=x
    run(x,"start")
  end
end
LEF.tick=E.tick

local function btnChange(b,isdown)
  local active=(not capture) and (not LEF.menu)
  if isdown then
    down[b]=now()
    if active then E.down(b) end
  else
    if active then E.up(b) end
    down[b]=nil
  end
  if next(down)==nil then sess=nil end
end

local function feed(c,d)
  if LEF.dead or rawget(_G,"LEF")~=LEF then return end
  if not ThePlayer or LEF.hud~=ThePlayer.HUD then return end
  local tt=now()
  RAW[#RAW+1]={c=c,t=tt}
  while #RAW>16 or (RAW[1] and tt-RAW[1].t>1) do table.remove(RAW,1) end
  if istap(c) then return end
  d=d and true or false
  local prev=ctlstate[c] or false
  if prev==d then return end
  ctlstate[c]=d
  local b=codemap[c]
  if not isnoise(c) then addlog(c,d,b) end
  if b then
    view[b]=(view[b] or 0)+(d and 1 or -1)
    if view[b]<0 then view[b]=0 end
  end
  if capture and capHandle(c,d) then return end
  if not b then return end
  if d then
    bcount[b]=(bcount[b] or 0)+1
    if bcount[b]==1 then btnChange(b,true) end
  else
    local n=(bcount[b] or 0)-1
    if n<0 then n=0 end
    bcount[b]=n
    if n==0 then btnChange(b,false) end
  end
end
LEF.feed=feed

function LEF.isDown(id) return (view[id] or 0)>0 end

-- тап по экрану тоже приходит как «контрол»: запоминаем такие коды и не считаем их кнопками геймпада
function LEF.learnTap()
  local t=now()
  local safe={}
  for _,list in pairs(DEFNAMES) do
    for _,n in ipairs(list) do
      local c=rawget(_G,n)
      if type(c)=="number" then safe[c]=true end
    end
  end
  local changed=false
  for _,e in ipairs(RAW) do
    if t-e.t<=.6 and not safe[e.c] and not tapcodes[e.c] then
      tapcodes[e.c]=true
      changed=true
    end
  end
  if changed then
    for bid,m in pairs(LEF.cfg.btnmap) do
      if type(m)=="table" then
        local nl={}
        for _,c in ipairs(m) do if not tapcodes[c] then nl[#nl+1]=c end end
        if #nl>0 then LEF.cfg.btnmap[bid]=nl else LEF.cfg.btnmap[bid]=nil end
      end
    end
    buildMap()
    LEF.save()
  end
end

function LEF.clearInput()
  if sess and sess.holding then
    local h=sess.holding
    sess.holding=nil
    run(h,"end")
  end
  view={} ctlstate={} bcount={} down={} sess=nil
end

-- ===================== реестр команд =====================
function LEF.register(def)
  if type(def)~="table" or not def.id or not def.name then
    say("register: нужны id и name")
    return
  end
  def.tab=def.tab or "Разное"
  if not def.actions then
    def.actions={{id="main",name=def.name,run=def.run,default=def.default,modes=def.modes}}
  end
  for _,a in ipairs(def.actions) do
    a.id=a.id or "main"
    a.name=a.name or def.name
    a.modes=a.modes or {"press","click","hold"}
    a.key=def.id.."."..a.id
  end
  local replaced=false
  for i,c in ipairs(LEF.cmds) do
    if c.id==def.id then LEF.cmds[i]=def replaced=true break end
  end
  if not replaced then LEF.cmds[#LEF.cmds+1]=def end
  LEF.byid[def.id]=def
  local has=false
  for _,t in ipairs(LEF.tabs) do if t==def.tab then has=true end end
  if not has then LEF.tabs[#LEF.tabs+1]=def.tab end
  if LEF.ready then LEF.rebuild() end
  return def
end

function LEF.rebuild()
  LEF.rebuildRT()
  LEF.rebuildTouch()
  if LEF.menu then pcall(function() LEF.menu:Go(LEF.menu.page) end) end
end

function LEF.loadModule(url)
  TheSim:QueryServer(url,function(a,ok,code)
    if not ok or type(a)~="string" or (type(code)=="number" and code~=200) then
      say("модуль не скачан: "..tostring(code))
      return
    end
    local f,e=loadstring(a)
    if not f then say("модуль, синтаксис: "..tostring(e)) return end
    local ok2,err=pcall(f)
    if not ok2 then say("модуль: "..tostring(err)) end
  end,"GET")
end

function LEF.addModule(url)
  for _,u in ipairs(LEF.cfg.modules) do if u==url then LEF.loadModule(url) return end end
  LEF.cfg.modules[#LEF.cfg.modules+1]=url
  LEF.save()
  LEF.loadModule(url)
  say("модуль добавлен и будет загружаться сам")
end

function LEF.removeModule(url)
  local n={}
  for _,u in ipairs(LEF.cfg.modules) do if u~=url then n[#n+1]=u end end
  LEF.cfg.modules=n
  LEF.save()
  say("модуль убран из автозагрузки (до перезахода ещё работает)")
end

-- ===================== экранные кнопки и расстановка =====================
local function nameOf(id)
  if id=="menu" then return "Кнопка меню" end
  local c=LEF.byid[id]
  return c and c.name or id
end

local function tbitems()
  local L={}
  if LEF.cfg.menubtn then L[#L+1]="menu" end
  for _,c in ipairs(LEF.cmds) do
    if c.touch~=false and LEF.cfg.touch[c.id] then L[#L+1]=c.id end
  end
  return L
end

local function idxOf(id)
  for i,c in ipairs(LEF.cmds) do if c.id==id then return i end end
  return 1
end

local function getpos(id)
  local p=LEF.cfg.pos[id]
  if type(p)=="table" and p.x and p.y then return p end
  if id=="menu" then return {x=-300,y=330} end
  local i=idxOf(id)
  return {x=-190+((i-1)%5)*95,y=330-math.floor((i-1)/5)*55}
end

function LEF.touchFire(id)
  local c=LEF.byid[id]
  if not c then return end
  local a=c.actions[1]
  if not a then return end
  local x={cmd=c,act=a}
  local m={}
  for _,v in ipairs(a.modes) do m[v]=true end
  if m.press or m.click then run(x,"fire") else run(x,"start") run(x,"end") end
end

function LEF.tap(id)
  if LEF.editing then
    LEF.sel=id
    LEF.rebuildTouch()
    LEF.edinfo()
    return
  end
  if id=="menu" then
    ThePlayer:DoTaskInTime(0,function() LEF.open() end)
  else
    LEF.touchFire(id)
  end
end

function LEF.rebuildTouch()
  if LEF.tbroot and LEF.tbroot.inst and LEF.tbroot.inst:IsValid() then LEF.tbroot:Kill() end
  LEF.tbroot=nil
  local root=LEF.root
  if not (root and root.inst and root.inst:IsValid()) then return end
  local grp=root:AddChild(Widget("LEFTouch"))
  LEF.tbroot=grp
  local al=LEF.cfg.alpha or .85
  for _,id in ipairs(tbitems()) do
    local p=getpos(id)
    local s=LEF.cfg.size[id] or 60
    local sel=LEF.editing and LEF.sel==id
    local col=sel and COL.sel or COL.btn
    local c={col[1],col[2],col[3],sel and 1 or al}
    local label
    if id=="menu" then
      label="LEF"
    else
      local cm=LEF.byid[id]
      label=cm and (cm.short or ucut((cm.name:match("%S+") or cm.name),6)) or id
    end
    mkbtn(grp,p.x,p.y,s*1.5,s*.75,label,function() LEF.tap(id) end,c,math.max(14,math.floor(s*.34)))
  end
end

function LEF.edinfo()
  if not LEF.edlab then return end
  local id=LEF.sel
  if not id then setfit(LEF.edlab,"Нет выбранной кнопки") return end
  local p=getpos(id)
  setfit(LEF.edlab,"Выбрано: "..nameOf(id).."  ("..math.floor(p.x)..", "..math.floor(p.y)..")")
end

function LEF.nudge(dx,dy)
  local id=LEF.sel
  if not id then return end
  local s=LEF.cfg.step or 10
  local p=getpos(id)
  LEF.cfg.pos[id]={x=p.x+dx*s,y=p.y+dy*s}
  LEF.save()
  LEF.rebuildTouch()
  LEF.edinfo()
end

function LEF.resize(d)
  local id=LEF.sel
  if not id then return end
  local s=(LEF.cfg.size[id] or 60)+d
  if s<36 then s=36 end
  if s>140 then s=140 end
  LEF.cfg.size[id]=s
  LEF.save()
  LEF.rebuildTouch()
end

function LEF.nextSel()
  local L=tbitems()
  if #L==0 then return end
  local idx=0
  for i,id in ipairs(L) do if id==LEF.sel then idx=i end end
  LEF.sel=L[(idx%#L)+1]
  LEF.rebuildTouch()
  LEF.edinfo()
end

function LEF.startEdit(id)
  if id=="menu" then LEF.cfg.menubtn=true elseif id then LEF.cfg.touch[id]=true end
  local L=tbitems()
  if #L==0 then say("нет экранных кнопок: включи их во вкладках команд") return end
  LEF.editing=true
  LEF.sel=id or L[1]
  if LEF.ed then LEF.ed:Show() end
  LEF.rebuildTouch()
  LEF.edinfo()
end

function LEF.endEdit()
  LEF.editing=false
  LEF.sel=nil
  if LEF.ed then LEF.ed:Hide() end
  LEF.rebuildTouch()
  LEF.save()
end

function LEF.resetLayout()
  LEF.cfg.pos={}
  LEF.cfg.size={}
  LEF.save()
  LEF.rebuildTouch()
  say("кнопки возвращены на места по умолчанию")
end

function LEF.resetAll()
  local mods=LEF.cfg.modules
  LEF.cfg=defcfg()
  LEF.cfg.modules=mods
  buildMap()
  LEF.save()
  LEF.rebuild()
  say("все настройки сброшены")
end

function LEF.buildEditor()
  local root=LEF.root
  local P=root:AddChild(Widget("LEFEdit"))
  P:SetPosition(0,120,0)
  P:Hide()
  LEF.ed=P
  rect(P,0,0,720,176,.05,.08,.09,.96)
  rect(P,0,86,716,3,.69,.78,.62,1)
  LEF.edlab=txt(P,0,62,26,"",{.95,.95,.87,1},690)
  mkbtn(P,-270,14,110,50,"Влево",function() LEF.nudge(-1,0) end,nil,22)
  mkbtn(P,-150,14,110,50,"Вправо",function() LEF.nudge(1,0) end,nil,22)
  mkbtn(P,-30,14,110,50,"Вверх",function() LEF.nudge(0,1) end,nil,22)
  mkbtn(P,90,14,110,50,"Вниз",function() LEF.nudge(0,-1) end,nil,22)
  local _,stl=mkbtn(P,230,14,150,50,"Шаг: "..(LEF.cfg.step or 10),function()
    LEF.cfg.step=((LEF.cfg.step or 10)==10) and 40 or 10
    LEF.stl:SetString("Шаг: "..LEF.cfg.step)
  end,nil,22)
  LEF.stl=stl
  mkbtn(P,-270,-50,110,50,"Меньше",function() LEF.resize(-8) end,nil,22)
  mkbtn(P,-150,-50,110,50,"Больше",function() LEF.resize(8) end,nil,22)
  mkbtn(P,-30,-50,110,50,"Дальше",function() LEF.nextSel() end,nil,22)
  mkbtn(P,160,-50,270,50,"Готово",function() LEF.endEdit() end,COL.on,24)
end

function LEF.buildHud()
  local hud=ThePlayer and ThePlayer.HUD
  if not hud then return end
  if LEF.root and LEF.root.inst and LEF.root.inst:IsValid() then LEF.root:Kill() end
  LEF.hud=hud
  local root=hud:AddChild(Widget("LEFROOT"))
  root:SetHAnchor(ANCHOR_MIDDLE)
  root:SetVAnchor(ANCHOR_MIDDLE)
  root:SetScaleMode(SCALEMODE_PROPORTIONAL)
  root:SetPosition(0,0,0)
  LEF.root=root
  local tk=root:AddChild(Widget("LEFTick"))
  tk.OnUpdate=function()
    local ok,e=pcall(LEF.tick)
    if not ok and not LEF.terr then LEF.terr=true say("таймер: "..tostring(e)) end
  end
  tk:StartUpdating()
  LEF.buildEditor()
  LEF.rebuildTouch()
end

-- ===================== меню (экран) =====================
local CX,CW=85,880
local L0=CX-CW/2+10

local function bindtext(a)
  local b=LEF.binding(a)
  if not b or type(b.keys)~="table" or #b.keys==0 then return "не назначено" end
  local t={}
  for _,k in ipairs(b.keys) do t[#t+1]=NAME[k] or k end
  local s=table.concat(t," + ")
  if b.plus then s=s.." + любая" end
  return s
end

local function ensure(a)
  local b=LEF.cfg.bind[a.key]
  if not b then
    local d=a.default
    local k={}
    if d and d.keys then for i,v in ipairs(d.keys) do k[i]=v end end
    b={keys=k,mode=(d and d.mode) or a.modes[1],plus=(d and d.plus) or false}
    LEF.cfg.bind[a.key]=b
  end
  if not b.mode then b.mode=a.modes[1] end
  return b
end

local function cycleMode(a)
  local b=ensure(a)
  local idx=1
  for i,m in ipairs(a.modes) do if m==b.mode then idx=i end end
  b.mode=a.modes[(idx%#a.modes)+1]
end

local HELP={
  "Раскладка: тапни кнопку на контроллере → «Назначить функцию» (часы Ванды — в списке).",
  "Привязка: кнопка или комбинация — кнопки держи вместе при назначении.",
  "Нажатие — сразу при нажатии комбинации.",
  "Клик — при отпускании, если держал меньше времени зажатия (вкладка «Экран»).",
  "Зажатие — после удержания; отпустил — конец действия (прицелы и т.п.).",
  "+люб. — сработает, если вместе с твоими кнопками нажата ещё любая другая.",
  "Точная комбинация приоритетнее «+любая»; чем больше кнопок, тем главнее.",
  "У команды может быть несколько действий: клик — одно, зажатие — другое.",
  "Кнопка в игре тоже срабатывает как обычно — выбирай комбинации, что не мешают.",
  "Консоль: LEF.open() — меню, LEF.resetLayout() — вернуть кнопки на место.",
  "Новая команда: LEF.register{...} или модуль: LEF.addModule('ссылка').",
}

local LEScreen=Class(Screen,function(self)
  Screen._ctor(self,"LEFMenu")
  self.page="map"
  self.rp=1
  self.tabtop=1
  self.ts={}
  self.lv=-1
  self:Build()
  self.inst:DoPeriodicTask(.1,function()
    local ok,e=pcall(function() self:PadTick() end)
    if not ok and not self.perr then self.perr=true say("тестер: "..tostring(e)) end
  end)
end)

function LEScreen:Build()
  local shade=self:AddChild(Image("images/global.xml","square.tex"))
  shade:SetVAnchor(ANCHOR_MIDDLE) shade:SetHAnchor(ANCHOR_MIDDLE)
  shade:ScaleToSize(4500,2600) shade:SetTint(.02,.04,.05,.85) shade:SetClickable(false)
  local r=self:AddChild(Widget("root"))
  self.root=r
  r:SetVAnchor(ANCHOR_MIDDLE) r:SetHAnchor(ANCHOR_MIDDLE) r:SetScaleMode(SCALEMODE_PROPORTIONAL)
  local sw,sh=TheSim:GetScreenSize()
  if type(sw)=="number" and type(sh)=="number" and sh>0 then
    local vw=sw/(sh/720)
    local m=math.min(1,vw*.97/1060)
    r:SetScale(m,m,m)
  end
  rect(r,0,0,1060,620,.07,.1,.11,1)
  rect(r,0,309,1060,4,.69,.78,.62,1)
  txt(r,-405,278,34,"LEF · команды",{.95,.95,.87,1})
  txt(r,-250,278,22,"v"..LEF.ver,{.69,.78,.62,1})
  mkbtn(r,445,276,150,48,"Закрыть",function() self:Close() end,COL.dim,26)
  self.msg=ltxt(r,L0,-215,CW-20,22,"Выбери вкладку слева",{.86,.91,.85,1})
  self:Go("map")
end

function LEScreen:Msg(s)
  if self.msg and self.msg.inst and self.msg.inst:IsValid() then setfit(self.msg,s) end
end

function LEScreen:Tabs()
  local T={{id="map",name="Раскладка"},{id="pad",name="Тестер"}}
  for _,n in ipairs(LEF.tabs) do T[#T+1]={id="t:"..n,name=n} end
  T[#T+1]={id="screen",name="Экран"}
  T[#T+1]={id="help",name="Правила"}
  return T
end

function LEScreen:Side()
  if self.sb then self.sb:Kill() end
  local sb=self.root:AddChild(Widget("sb"))
  self.sb=sb
  local T=self:Tabs()
  local per=7
  self.tabtop=math.max(1,math.min(self.tabtop or 1,math.max(1,#T-per+1)))
  for i=1,per do
    local t=T[self.tabtop+i-1]
    if t then
      local on=(t.id==self.page)
      mkbtn(sb,-445,225-(i-1)*58,150,50,ucut(t.name,11),function()
        self.rp=1
        self.arm=nil
        self:Go(t.id)
      end,on and COL.on or COL.btn,24)
    end
  end
  if #T>per then
    mkbtn(sb,-480,-215,64,40,"^",function() self.tabtop=self.tabtop-1 self:Side() end,COL.dim,26)
    mkbtn(sb,-410,-215,64,40,"v",function() self.tabtop=self.tabtop+1 self:Side() end,COL.dim,26)
  end
end

function LEScreen:Go(id)
  self.page=id
  if self.pg then self.pg:Kill() end
  local pg=self.root:AddChild(Widget("pg"))
  self.pg=pg
  self.tw={} self.lg=nil self.ts={} self.lv=-1 self.dl=nil self.dr=nil self.mp=nil self.bound=nil
  self:Side()
  local ok,e=pcall(function()
    if id=="pad" then self:PadPage(pg)
    elseif id=="map" then self:MapPage(pg)
    elseif id=="help" then self:HelpPage(pg)
    elseif id=="screen" then self:RowsPage(pg,self:ScreenRows())
    else self:RowsPage(pg,self:CmdRows(id:sub(3))) end
  end)
  if not ok then say("окно: "..tostring(e)) end
end

-- ---- контроллер по фото (общая отрисовка) ----
local BTNRU={LS="левый стик (нажатие)",RS="правый стик (нажатие)",SELECT="Select",START="Menu",
  DPAD_UP="крестовина вверх",DPAD_DOWN="крестовина вниз",DPAD_LEFT="крестовина влево",DPAD_RIGHT="крестовина вправо"}
local function btnname(id) return BTNRU[id] or id end

function LEScreen:DrawPad(pg,ox,oy,sc,ontap)
  local function X(px) return ox+(px-540)*sc end
  local function Y(py) return oy-(py-300)*sc end
  self.tw={}
  local ls,rs
  for _,b in ipairs(BTNS) do
    local w=mkbtn(pg,X(b.x),Y(b.y),b.w*sc,b.h*sc,b.lb,function() ontap(b.id) end,COL.idle,22)
    self.tw[b.id]=w
    if b.id=="LS" then ls=b elseif b.id=="RS" then rs=b end
  end
  self.dlp={x=X(ls.x),y=Y(ls.y)}
  self.drp={x=X(rs.x),y=Y(rs.y)}
  self.dl=rect(pg,self.dlp.x,self.dlp.y,12,12,.4,.9,1,1)
  self.dr=rect(pg,self.drp.x,self.drp.y,12,12,.4,.9,1,1)
  self.dsc=sc
end

-- ---- вкладка «Тестер» ----
function LEScreen:PadPage(pg)
  txt(pg,-170,250,22,"Тестер: подсветка = нажато",{.8,.85,.8,1})
  self:DrawPad(pg,-170,30,.5,function(id) self:CalTap(id) end)
  txt(pg,292,250,22,"Последние нажатия",{.8,.85,.8,1})
  self.lg={}
  for i=1,9 do self.lg[i]=ltxt(pg,60,205-(i-1)*34,465,20,"",{.88,.95,.88,1}) end
  ltxt(pg,L0,-168,CW-20,20,"Калибровка: тапни кнопку на схеме, потом нажми её на геймпаде.",{.7,.78,.74,1})
  ltxt(pg,L0,-192,CW-20,20,"Нужна для кнопок, которые не определились (оранжевые строки).",{.7,.78,.74,1})
  mkbtn(pg,CX+330,-270,260,44,"Сбросить калибровку",function()
    LEF.cfg.btnmap={}
    buildMap()
    LEF.save()
    self:Msg("Калибровка сброшена")
  end,COL.bad,22)
end

-- ---- вкладка «Раскладка» ----
function LEScreen:AllActs()
  local L={}
  for _,c in ipairs(LEF.cmds) do
    for _,a in ipairs(c.actions) do
      local lab=c.tab.." · "..c.name
      if #c.actions>1 then lab=lab.." / "..a.name end
      L[#L+1]={cmd=c,act=a,label=lab}
    end
  end
  return L
end

function LEScreen:MapPage(pg)
  self.bound={}
  for _,x in ipairs(self:AllActs()) do
    local b=LEF.binding(x.act)
    if b and type(b.keys)=="table" then
      for _,k in ipairs(b.keys) do self.bound[k]=true end
    end
  end
  txt(pg,-170,250,22,"Контроллер: тапни кнопку",{.8,.85,.8,1})
  self:DrawPad(pg,-170,30,.5,function(id) self:MapTap(id) end)
  self:MapPanel()
  txt(pg,-170,-168,18,"Зелёные — на кнопку уже что-то назначено",{.7,.78,.74,1},330)
end

function LEScreen:MapTap(id)
  if self.mcal then self:CalTap(id) return end
  self.msel=id
  self.pick=false
  self:MapPanel()
end

function LEScreen:MapPanel()
  if self.mp then self.mp:Kill() end
  local mp=self.pg:AddChild(Widget("mp"))
  self.mp=mp
  local PX,PW=60,465
  local cx=PX+PW/2
  rect(mp,cx,22,PW,392,.09,.13,.14,1)
  rect(mp,cx,216,PW,3,.69,.78,.62,1)
  local id=self.msel
  if self.pick and id and not self.mcal then self:PickView(mp,cx,PW,id) return end
  if not id then
    txt(mp,cx,150,24,"Выбери кнопку на контроллере слева",{.9,.95,.9,1},PW-20)
    txt(mp,cx,112,20,"и назначь ей любую функцию",{.7,.78,.74,1},PW-20)
  else
    txt(mp,cx,190,26,"Кнопка: "..btnname(id),{.95,.9,.6,1},PW-20)
    local rows={}
    for _,x in ipairs(self:AllActs()) do
      local b=LEF.binding(x.act)
      if b and type(b.keys)=="table" and #b.keys>0 then
        local has=false
        for _,k in ipairs(b.keys) do if k==id then has=true end end
        if has then rows[#rows+1]=x.label.." — "..bindtext(x.act).." · "..(MODEN[b.mode or x.act.modes[1]] or "?") end
      end
    end
    if #rows==0 then ltxt(mp,PX+14,150,PW-28,20,"Пока ничего не назначено",{.7,.78,.74,1}) end
    for i=1,math.min(4,#rows) do ltxt(mp,PX+14,155-(i-1)*40,PW-28,19,rows[i],{.85,.95,.88,1}) end
    if #rows>4 then ltxt(mp,PX+14,5,PW-28,18,"...и ещё "..(#rows-4).." (смотри на вкладках команд)",{.7,.78,.74,1}) end
    mkbtn(mp,cx,-40,PW-40,46,"Назначить функцию...",function()
      self.mcal=false
      self.pick=true
      self.pickpage=1
      self:MapPanel()
    end,COL.on,24)
    mkbtn(mp,cx,-95,PW-40,46,"Снять одиночные привязки",function() self:ClearSingle(id) end,COL.bad,22)
  end
  mkbtn(mp,cx,-150,PW-40,46,self.mcal and "Режим: калибровка кнопок" or "Режим: назначение функций",function()
    self.mcal=not self.mcal
    if self.mcal then
      self:Msg("Калибровка: тапни кнопку и нажми её на геймпаде")
    else
      capCancel()
      self:Msg("Режим назначения функций")
    end
    self:MapPanel()
  end,self.mcal and COL.sel or COL.btn,22)
end

function LEScreen:PickView(mp,cx,PW,id)
  txt(mp,cx,190,24,"Функция для кнопки «"..btnname(id).."»",{.95,.9,.6,1},PW-20)
  local L=self:AllActs()
  local per=5
  local pages=math.max(1,math.ceil(#L/per))
  self.pickpage=math.max(1,math.min(self.pickpage or 1,pages))
  for i=1,per do
    local x=L[(self.pickpage-1)*per+i]
    if x then
      local y=145-(i-1)*50
      ltxt(mp,74,y,PW-150,20,x.label,{.88,.95,.9,1})
      mkbtn(mp,60+PW-62,y,100,40,"Выбрать",function() self:PickAct(x) end,COL.btn,20)
    end
  end
  mkbtn(mp,cx-140,-108,120,42,"Назад",function() self.pickpage=self.pickpage-1 self:MapPanel() end,COL.btn,22)
  txt(mp,cx,-108,22,self.pickpage.." / "..pages,{.86,.91,.85,1})
  mkbtn(mp,cx+140,-108,120,42,"Вперёд",function() self.pickpage=self.pickpage+1 self:MapPanel() end,COL.btn,22)
  mkbtn(mp,cx,-155,200,42,"Отмена",function() self.pick=false self:MapPanel() end,COL.bad,22)
end

function LEScreen:PickAct(x)
  local id=self.msel
  local a=x.act
  local b=ensure(a)
  b.keys={id}
  local ok=false
  for _,m in ipairs(a.modes) do if m==b.mode then ok=true end end
  if not ok then b.mode=a.modes[1] end
  LEF.save()
  LEF.rebuildRT()
  local others={}
  for _,y in ipairs(self:AllActs()) do
    if y.act~=a then
      local bb=LEF.binding(y.act)
      if bb and type(bb.keys)=="table" and #bb.keys==1 and bb.keys[1]==id and (bb.mode or y.act.modes[1])==b.mode then
        others[#others+1]=y.label
      end
    end
  end
  self.pick=false
  local m="Назначено: "..x.label.." → "..btnname(id).." ("..(MODEN[b.mode] or "?")..")"
  if #others>0 then m=m.."  ВНИМАНИЕ: то же у "..table.concat(others,", ") end
  self:Go("map")
  self:Msg(m)
end

function LEScreen:ClearSingle(id)
  local n=0
  for _,x in ipairs(self:AllActs()) do
    local b=LEF.binding(x.act)
    if b and type(b.keys)=="table" and #b.keys==1 and b.keys[1]==id then
      local bb=ensure(x.act)
      bb.keys={}
      n=n+1
    end
  end
  LEF.save()
  LEF.rebuildRT()
  self:Go("map")
  self:Msg("Снято одиночных привязок: "..n)
end

function LEScreen:CalTap(id)
  if capture and self.sel==id then
    capCancel()
    return
  end
  if capture then capCancel() end
  self.sel=id
  self:Msg("Нажми на геймпаде кнопку «"..id.."» (тапни её на схеме ещё раз — отмена)")
  startCapture("cal",function(cp,ok)
    self.sel=nil
    if ok and #cp.codes>0 then
      for bid,m in pairs(LEF.cfg.btnmap) do
        if bid~=id and type(m)=="table" then
          local nlist={}
          for _,c in ipairs(m) do
            local keep=true
            for _,c2 in ipairs(cp.codes) do if c==c2 then keep=false end end
            if keep then nlist[#nlist+1]=c end
          end
          if #nlist>0 then LEF.cfg.btnmap[bid]=nlist else LEF.cfg.btnmap[bid]=nil end
        end
      end
      LEF.cfg.btnmap[id]=cp.codes
      buildMap()
      LEF.save()
      self:Msg(id..": запомнено ("..#cp.codes.." код.)")
    else
      self:Msg("Калибровка отменена")
    end
  end)
end

local function axv(n)
  local c=rawget(_G,n)
  if type(c)~="number" then return 0 end
  return TheInput:GetAnalogControlValue(c) or 0
end

function LEScreen:PadTick()
  if (self.page~="pad" and self.page~="map") or not self.tw then return end
  local map=(self.page=="map")
  for id,w in pairs(self.tw) do
    local st=0
    if self.sel==id or (map and self.msel==id) then st=2
    elseif LEF.isDown(id) then st=1
    elseif map and self.bound and self.bound[id] then st=3 end
    if self.ts[id]~=st then
      self.ts[id]=st
      local c=COL.idle
      if st==2 then c=COL.sel elseif st==1 then c=COL.on elseif st==3 then c=COL.bound end
      w.image:SetTint(c[1],c[2],c[3],c[4])
    end
  end
  local rad=172*(self.dsc or .5)*.3
  if self.dl then
    local lx=axv("CONTROL_MOVE_RIGHT")-axv("CONTROL_MOVE_LEFT")
    local ly=axv("CONTROL_MOVE_UP")-axv("CONTROL_MOVE_DOWN")
    self.dl:SetPosition(self.dlp.x+lx*rad,self.dlp.y+ly*rad,0)
  end
  if self.dr then
    local rx=axv("CONTROL_PRESET_RSTICK_RIGHT")-axv("CONTROL_PRESET_RSTICK_LEFT")
    local ry=axv("CONTROL_PRESET_RSTICK_UP")-axv("CONTROL_PRESET_RSTICK_DOWN")
    self.dr:SetPosition(self.drp.x+rx*rad,self.drp.y+ry*rad,0)
  end
  if self.lg and self.lv~=LEF.logver then
    self.lv=LEF.logver
    for i=1,9 do
      local e=LOG[i]
      local t=self.lg[i]
      if e then
        setfit(t,(e.d and "+ " or "- ")..(e.b or "?").."  "..e.s)
        if e.b then t:SetColour(.85,1,.85,1) else t:SetColour(1,.65,.35,1) end
      else
        setfit(t,"")
      end
    end
  end
end

-- ---- вкладка «Правила» ----
function LEScreen:HelpPage(pg)
  txt(pg,CX,250,26,"Правила работы команд",{.95,.9,.6,1})
  for i,s in ipairs(HELP) do
    ltxt(pg,L0,205-(i-1)*38,CW-20,21,s,{.88,.92,.88,1})
  end
end

-- ---- строки вкладок ----
function LEScreen:CmdRows(tab)
  local R={}
  for _,c in ipairs(LEF.cmds) do
    if c.tab==tab then
      R[#R+1]={t="title",c=c}
      for _,a in ipairs(c.actions) do R[#R+1]={t="act",c=c,a=a} end
      for _,p in ipairs(c.params or {}) do
        R[#R+1]={t="num",name=p.name or p.id,min=p.min or 0,max=p.max or 100,step=p.step or 1,
          get=function() return LEF.param(c,p.id) end,
          set=function(v) LEF.cfg.param[c.id.."."..p.id]=v end}
      end
      if c.touch~=false then
        R[#R+1]={t="tog",name="Экранная кнопка",
          get=function() return LEF.cfg.touch[c.id]==true end,
          set=function(v) LEF.cfg.touch[c.id]=v or nil LEF.rebuildTouch() end,
          extra="Положение",exfn=function() self:Edit(c.id) end}
      end
    end
  end
  return R
end

function LEScreen:ScreenRows()
  local R={}
  R[#R+1]={t="title",name="Кнопка меню",desc="Экранная кнопка и привязка на геймпаде"}
  R[#R+1]={t="tog",name="Кнопка меню на экране",
    get=function() return LEF.cfg.menubtn end,
    set=function(v)
      if not v then
        local m=LEF.byid.menu
        local b=m and LEF.binding(m.actions[1])
        if not (b and type(b.keys)=="table" and #b.keys>0) then
          self:Msg("Сначала назначь привязку открытия меню ниже, иначе не вернёшься")
          return
        end
      end
      LEF.cfg.menubtn=v
      LEF.rebuildTouch()
    end,
    extra="Положение",exfn=function() self:Edit("menu") end}
  local m=LEF.byid.menu
  if m then R[#R+1]={t="act",c=m,a=m.actions[1]} end
  R[#R+1]={t="title",name="Общее",desc="Время зажатия, прозрачность, расстановка"}
  R[#R+1]={t="num",name="Время зажатия, с",min=.1,max=1.5,step=.05,
    get=function() return LEF.cfg.hold or .35 end,
    set=function(v) LEF.cfg.hold=v end}
  R[#R+1]={t="num",name="Прозрачность кнопок",min=.2,max=1,step=.1,
    get=function() return LEF.cfg.alpha or .85 end,
    set=function(v) LEF.cfg.alpha=v LEF.rebuildTouch() end}
  R[#R+1]={t="btn",name="Расставить экранные кнопки",label="Открыть",fn=function() self:Edit(nil) end}
  R[#R+1]={t="btn",name="Вернуть кнопки на места",label="Сброс",fn=function()
    if self.arm~="layout" then self.arm="layout" self:Msg("Нажми ещё раз — подтвердить сброс расположения") return end
    self.arm=nil
    LEF.resetLayout()
    self:Msg("Расположение сброшено")
  end}
  R[#R+1]={t="btn",name="Сбросить все настройки",label="Сброс",fn=function()
    if self.arm~="all" then self.arm="all" self:Msg("Нажми ещё раз — подтвердить полный сброс") return end
    self.arm=nil
    LEF.resetAll()
    self:Go("screen")
    self:Msg("Все настройки сброшены")
  end}
  return R
end

function LEScreen:RowsPage(pg,R)
  local per=5
  local pages=math.max(1,math.ceil(#R/per))
  self.rp=math.max(1,math.min(self.rp or 1,pages))
  for i=1,per do
    local row=R[(self.rp-1)*per+i]
    if row then self:DrawRow(pg,row,190-(i-1)*72) end
  end
  if #R==0 then txt(pg,CX,100,26,"Тут пока нет команд",{.7,.78,.74,1}) end
  mkbtn(pg,CX-120,-270,120,44,"Назад",function() self.rp=self.rp-1 self:Go(self.page) end,COL.btn,24)
  txt(pg,CX,-270,24,self.rp.." / "..pages,{.86,.91,.85,1})
  mkbtn(pg,CX+120,-270,120,44,"Вперёд",function() self.rp=self.rp+1 self:Go(self.page) end,COL.btn,24)
end

function LEScreen:DrawRow(pg,row,y)
  rect(pg,CX,y-35,CW,1,.27,.36,.34,1)
  local function chg()
    LEF.save()
    LEF.rebuildRT()
    self:Go(self.page)
  end
  if row.t=="title" then
    local n=row.c and row.c.name or row.name
    local d=row.c and row.c.desc or row.desc
    ltxt(pg,L0,y+12,CW-20,30,n or "",{.95,.9,.6,1})
    ltxt(pg,L0,y-16,CW-20,20,d or "",{.75,.8,.78,1})
  elseif row.t=="act" then
    local a,c=row.a,row.c
    local label=(#c.actions>1) and a.name or "Привязка"
    ltxt(pg,L0,y,215,24,label)
    ltxt(pg,-125,y,230,22,bindtext(a),{.8,.95,.85,1})
    local b=LEF.binding(a)
    local mode=(b and b.mode) or a.modes[1]
    mkbtn(pg,155,y,84,46,"Назн.",function() self:Assign(a) end,COL.btn,22)
    mkbtn(pg,258,y,110,46,MODEN[mode] or "?",function() cycleMode(a) chg() end,COL.btn,21)
    mkbtn(pg,355,y,72,46,"+люб.",function() local bb=ensure(a) bb.plus=not bb.plus chg() end,(b and b.plus) and COL.on or COL.btn,20)
    mkbtn(pg,433,y,72,46,"Сброс",function() LEF.cfg.bind[a.key]=nil chg() end,COL.btn,20)
    mkbtn(pg,497,y,44,46,"X",function()
      local bb=ensure(a)
      bb.keys={}
      chg()
    end,COL.bad,22)
  elseif row.t=="num" then
    ltxt(pg,L0,y,430,24,row.name)
    local v=row.get()
    txt(pg,330,y,26,string.format("%g",v),{.95,.95,.87,1})
    mkbtn(pg,425,y,60,46,"-",function()
      row.set(math.floor(math.max(row.min,v-row.step)*1000+.5)/1000)
      chg()
    end,COL.btn,28)
    mkbtn(pg,495,y,60,46,"+",function()
      row.set(math.floor(math.min(row.max,v+row.step)*1000+.5)/1000)
      chg()
    end,COL.btn,28)
  elseif row.t=="tog" then
    ltxt(pg,L0,y,400,24,row.name)
    local on=row.get()
    mkbtn(pg,row.extra and 300 or 440,y,130,46,on and "ВКЛ" or "ВЫКЛ",function()
      row.set(not on)
      chg()
    end,on and COL.on or COL.btn,22)
    if row.extra then mkbtn(pg,455,y,170,46,row.extra,function() row.exfn() end,COL.btn,22) end
  elseif row.t=="btn" then
    ltxt(pg,L0,y,560,24,row.name)
    mkbtn(pg,440,y,170,46,row.label,function() row.fn() end,COL.btn,22)
  end
end

-- ---- назначение кнопок ----
function LEScreen:CapShow(line)
  self:CapHide()
  local ov=self.root:AddChild(Widget("ov"))
  self.ov=ov
  local dim=rect(ov,CX,0,CW+20,540,.03,.05,.06,.95)
  dim:SetClickable(true)
  txt(ov,CX,90,32,"Назначение кнопки",{.95,.9,.6,1})
  self.ovt=txt(ov,CX,30,24,line,{.9,.95,.9,1},CW)
  txt(ov,CX,-10,22,"Держи комбинацию вместе, потом отпусти",{.75,.8,.78,1})
  mkbtn(ov,CX,-100,220,52,"Отмена",function() capCancel() end,COL.bad,26)
end

function LEScreen:CapHide()
  if self.ov then
    self.ov:Kill()
    self.ov=nil
    self.ovt=nil
  end
end

function LEScreen:Assign(a)
  self:CapShow("Нажми кнопку или комбинацию на геймпаде")
  startCapture("bind",function(cp,ok)
    self.inst:DoTaskInTime(0,function()
      self:CapHide()
      if ok and #cp.keys>0 then
        local b=ensure(a)
        b.keys=cp.keys
        LEF.save()
        LEF.rebuildRT()
        self:Msg("Назначено: "..bindtext(a))
      else
        self:Msg("Назначение отменено")
      end
      self:Go(self.page)
    end)
  end)
end

function LEF.capMsg(s)
  if LEF.menu and LEF.menu.ovt then setfit(LEF.menu.ovt,s) end
end

function LEScreen:Edit(id)
  self:Close()
  ThePlayer:DoTaskInTime(.15,function() LEF.startEdit(id) end)
end

function LEScreen:Close()
  capCancel()
  if TheFrontEnd:GetActiveScreen()==self then TheFrontEnd:PopScreen(self) end
end

function LEScreen:OnDestroy()
  LEF.menu=nil
  LEF.clearInput()
  if Screen.OnDestroy then Screen.OnDestroy(self) end
end

function LEScreen:OnControl(c,d)
  pcall(feed,c,d)
  if capture and codemap[c] then return true end
  if c==CONTROL_CANCEL then
    if self.page=="pad" or self.page=="map" or capture then return true end
    if not d then self:Close() end
    return true
  end
  return Screen.OnControl(self,c,d)
end

function LEF.open()
  if LEF.menu or LEF.dead then return end
  local p=ThePlayer
  if not p or not p.HUD or TheFrontEnd:GetActiveScreen()~=p.HUD then
    say("сначала закрой другие окна")
    return
  end
  if LEF.editing then LEF.endEdit() end
  LEF.clearInput()
  local ok,s=pcall(LEScreen)
  if not ok then say("меню: "..tostring(s)) return end
  LEF.menu=s
  TheFrontEnd:PushScreen(s)
end

function LEF.shutdown()
  LEF.dead=true
  if LEF.menu then pcall(function() LEF.menu:Close() end) end
  if LEF.root and LEF.root.inst and LEF.root.inst:IsValid() then LEF.root:Kill() end
end

-- ===================== встроенные команды =====================
function LEF.builtins()
  LEF.register{
    id="menu",name="Открыть меню",tab="Система",desc="Окно настроек LEF (кнопка LEF на экране тоже открывает его)",touch=false,
    run=function(ph,ctx)
      ThePlayer:DoTaskInTime(0,function() LEF.open() end)
    end,
  }

  local function useWatch(prefab,label)
    return function(ph,ctx)
      local p=ThePlayer
      local inv=p and p.replica.inventory
      if not inv then return end
      local w=inv:FindItem(function(x) return x.prefab==prefab end)
      if not w then ctx.say("нет в инвентаре: "..label) return end
      local pc=p.components.playercontroller
      if pc and pc.DoControllerUseItemOnSelfFromInvTile then
        pc:DoControllerUseItemOnSelfFromInvTile(w)
      else
        inv:ControllerUseItemOnSelfFromInvTile(w)
      end
    end
  end
  LEF.register{
    id="warp",name="Часы обратного хода",tab="Ванда",short="Назад",
    desc="Применяет часы из инвентаря (проверено)",
    default={keys={"DPAD_UP","LB"},mode="press"},
    run=useWatch("pocketwatch_warp","Часы обратного хода"),
  }
  LEF.register{
    id="recall",name="Часы возвращения",tab="Ванда",short="Возвр",
    desc="Применяет часы возвращения из инвентаря (не проверено)",
    run=useWatch("pocketwatch_recall","Часы возвращения"),
  }
  LEF.register{
    id="heal",name="Часы второго шанса",tab="Ванда",short="Лечен",
    desc="Применяет часы лечения из инвентаря (не проверено)",
    run=useWatch("pocketwatch_heal","Часы второго шанса"),
  }

  local AIM={held=false,aim=false,hu=0}
  local function P(k) return LEF.param(LEF.byid.staff,k) end
  local function ax(k)
    local c=rawget(_G,k)
    return c and TheInput:GetAnalogControlValue(c) or 0
  end
  local function stick()
    local x=ax("CONTROL_PRESET_RSTICK_RIGHT")-ax("CONTROL_PRESET_RSTICK_LEFT")
    local y=ax("CONTROL_PRESET_RSTICK_UP")-ax("CONTROL_PRESET_RSTICK_DOWN")
    local n=math.sqrt(x*x+y*y)
    local dz=P("DZ")
    if n<dz then return 0,0,0 end
    local m=math.min(n,1)
    local f=((m-dz)/(1-dz))^P("P")
    return f*P("MAX"),x/n,y/n
  end
  local function calc()
    local px,_,pz=ThePlayer.Transform:GetWorldPosition()
    local d,x,y=stick()
    if d<=0 then return Vector3(px,0,pz) end
    local r,c=TheCamera:GetRightVec(),TheCamera:GetDownVec()
    return Vector3(px+(r.x*x-c.x*y)*d,0,pz+(r.z*x-c.z*y)*d)
  end
  local function patch(s)
    local r=s.components.reticule
    if not r then return end
    r.LEo=r.LEo or r.targetfn
    r.targetfn=function(...)
      if AIM.held or GetTime()<AIM.hu then
        local ok,pos=pcall(calc)
        if ok and pos then return pos end
        if not ok and not AIM.e then AIM.e=1 say(pos) end
      end
      return r.LEo(...)
    end
  end
  local function block()
    local hud=ThePlayer.HUD
    local inv=hud and hud.controls and hud.controls.inv
    if not inv then return end
    for _,n in ipairs({"CursorLeft","CursorRight","CursorUp","CursorDown"}) do
      if inv[n] then
        inv["LEo"..n]=inv["LEo"..n] or inv[n]
        inv[n]=function(s,...)
          if AIM.held and AIM.aim then return end
          return s["LEo"..n](s,...)
        end
      end
    end
    local ks={}
    for _,k in ipairs({"CONTROL_INVENTORY_LEFT","CONTROL_INVENTORY_RIGHT","CONTROL_INVENTORY_UP","CONTROL_INVENTORY_DOWN"}) do
      local c=rawget(_G,k)
      if c then ks[c]=1 end
    end
    inv.LEoOC=inv.LEoOC or inv.OnControl
    inv.OnControl=function(s,c,d)
      if AIM.held and AIM.aim and ks[c] then return true end
      return s.LEoOC(s,c,d)
    end
  end
  LEF.register{
    id="staff",name="Ленивый исследователь: прицел",tab="Посох",
    desc="Зажми — кольцо прицела двигается правым стиком; отпусти — телепорт",touch=false,
    params={
      {id="DZ",name="Мёртвая зона",def=.15,min=.05,max=.6,step=.05},
      {id="P",name="Плавность",def=3,min=1,max=6,step=.5},
      {id="MAX",name="Дальность",def=30,min=5,max=60,step=5},
      {id="MIN",name="Мин. дистанция для ТП",def=1.5,min=0,max=10,step=.5},
    },
    actions={{
      id="aim",name="Прицел",modes={"hold"},
      default={keys={"DPAD_UP"},mode="hold"},
      run=function(ph,ctx)
        local p=ThePlayer
        if ph=="start" then
          AIM.held=true AIM.aim=false
          local e=p.replica.inventory:GetEquippedItem(EQUIPSLOTS.HANDS)
          if e and e.prefab=="orangestaff" then
            AIM.aim=true
            patch(e)
            block()
          else
            ctx.say("возьми «Ленивого исследователя» в руки")
          end
        elseif ph=="end" then
          local was=AIM.aim
          AIM.held=false AIM.aim=false AIM.hu=GetTime()+.4
          local d=stick()
          if was and d>=ctx.param("MIN") then
            p.components.playercontroller:DoControllerAltActionButton()
          end
        end
      end,
    }},
  }
end

-- ===================== запуск =====================
buildNames()
LEF.builtins()
TheInput:AddGeneralControlHandler(function(c,d)
  local ok,e=pcall(feed,c,d)
  if not ok and not LEF.ferr then LEF.ferr=true say("ввод: "..tostring(e)) end
end)
LEF.loadcfg(function()
  buildMap()
  if LEF.calreset then
    LEF.calreset=nil
    LEF.save()
    say("старая калибровка сброшена (она могла быть сломана тапами)")
  end
  LEF.ready=true
  LEF.buildHud()
  LEF.rebuildRT()
  for _,u in ipairs(LEF.cfg.modules) do LEF.loadModule(u) end
  say("загружено. Меню: кнопка LEF сверху экрана или LEF.open()")
end)
