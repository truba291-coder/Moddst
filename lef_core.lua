-- DST Mobile QoL 4: bootstrap v2.0.2 R49 (context HUD and alignment fix)
if not rawget(_G,"ThePlayer") or not ThePlayer.HUD then if rawget(_G,"Networking_SystemMessage") then Networking_SystemMessage("QoL: switch to Local console in your world") else print("QoL: switch to Local console in your world") end;return end
local editor=rawget(_G,"MW_BP_SCREEN");if editor and not (editor.inst and editor.inst:IsValid()) then rawset(_G,"MW_BP_SCREEN",nil);rawset(_G,"MW_BP_OPENING",false) end
if rawget(_G,"MW_BP_SCREEN") or rawget(_G,"MQ4_HUD_SAVING") then Networking_SystemMessage("QoL: закрой редактор после сохранения");return end
local function installingBusy(p)
 local k,f,w=p._mqkitchen,p._mq7,p._mqstore
 return rawget(_G,"MW_BP_SCREEN") or rawget(_G,"MQ4_HUD_SAVING") or (k and k.active) or (w and w.active) or (f and (f.tilling or ((f.farmmode or 0)>0 and not f.smartidle)))
end
if installingBusy(ThePlayer) then Networking_SystemMessage("QoL: останови кухню, склад и огород перед обновлением");return end
local oldOpacity=ThePlayer._mq45opacity;local oldProfile=ThePlayer._mq47profile
if (oldOpacity and (oldOpacity.layoutInFlight or oldOpacity.backupBusy)) or (oldProfile and oldProfile.saving) then Networking_SystemMessage("QoL: дождись подтверждения записи HUD или перезайди в мир");return end
-- Presentation helpers only: no server-side health or gameplay changes.
local function installPresentation(p)
 local log={};rawset(_G,"MQ193_NOTICES",log)
 rawset(_G,"MQ193_LOG",function(category,message)
  local entry=tostring(category)..": "..tostring(message)
  if log[#log]~=entry then log[#log+1]=entry;if #log>12 then table.remove(log,1) end end
 end)
 local W=require("widgets/widget")
 local I=require("widgets/image")
 local T=require("widgets/text")
 -- Shared visual system. Only noninteractive native images, no external textures.
 local function themeCard(parent,x,y,w,h)
  local function layer(dx,dy,ww,hh,r,g,b,a)
   local q=parent:AddChild(I("images/global.xml","square.tex"))
   q:SetPosition(x+dx,y+dy,0);q:ScaleToSize(ww,hh);q:SetTint(r,g,b,a);q:SetClickable(false);return q
  end
  -- HUD only: one translucent backing and a hairline accent.
  layer(0,-2,w+2,h+2,.025,.04,.045,.56)
  layer(0,0,w,h,.065,.095,.105,.94)
  layer(0,h/2-1,w-5,2,.69,.78,.62,.94)
 end
 rawset(_G,"MQ4_THEME_CARD",themeCard)
 local alternatives={
  cane={"orangestaff","walking_stick"},perogies={"dragonpie","healingsalve"},
  deerclops_eyeball={"horn","spear"},jellybeans={"honey","spice_garlic"},
  pocketwatch_recall={"pocketwatch_heal","pocketwatch_warp"},gardeneerhat={"farm_hoe","seeds"},
  farm_plow_item={"farm_hoe","shovel"},farm_hoe={"golden_farm_hoe","shovel"},
  cookbook={"portablecookpot_item","cookpot"},cookpot={"portablecookpot_item","cookbook"},
  portablecookpot_item={"cookpot","cookbook"},beef_bell={"saddle_basic","horn"},
  minerhat={"lantern","torch"},lightbulb={"fireflies","torch"},
  backpack={"piggyback","cutgrass"},wateringcan={"premiumwateringcan","ice"},
  lantern={"torch","lighter"},potato_seeds={"seeds"},saddle_basic={"horn","beef_bell"},
 }
 local short={cane="RUN",orangestaff="RUN",perogies="HP",dragonpie="HP",deerclops_eyeball="BOSS",
 spear="DMG",jellybeans="BUFF",lantern="LAMP",lightbulb="FUEL",minerhat="TIME",torch="FIRE",
 pocketwatch_recall="DAY",backpack="PICK",fishingrod="FISH",farm_hoe="TILL",farm_plow_item="GRID",
 seeds="SEED",potato_seeds="PAIR",gardeneerhat="CARE",wateringcan="WATR",pumpkin="CROP",
 cookpot="POT",cookbook="BOOK",meatballs="FOOD",portablecookpot_item="CHEF",beef_bell="BEEF",saddle_basic="RIDE"}
 local cache={}
 local function atlas(n)
  local cached=cache[n]
  if cached and cached.path then return cached.path,cached.tex end
  if cached and GetTime()<cached.retry then return nil end
  local tex=n..".tex";local list,seen={},{}
  local function add(a,t)
   t=t or tex
   if type(a)=="string" and type(t)=="string" then
    local key=a.."|"..t
    if not seen[key] then seen[key]=true;list[#list+1]={a,t} end
   end
  end
  if type(GetInventoryItemAtlas)=="function" then
   local ok,a=pcall(GetInventoryItemAtlas,tex,true);if ok then add(a) end
   local ok2,a2=pcall(GetInventoryItemAtlas,tex);if ok2 then add(a2) end
  end
  local recipe=(rawget(_G,"AllRecipes") or {})[n]
  if recipe then
   pcall(function() add(recipe:GetAtlas(),recipe:GetImage()) end)
   add(recipe.atlas,recipe.image)
  end
  for _,a in ipairs({"images/inventoryimages.xml","images/inventoryimages1.xml","images/inventoryimages2.xml","images/inventoryimages3.xml","images/inventoryimages4.xml","images/inventoryimages5.xml"}) do add(a) end
  if TheSim.AtlasContains then
   for _,pair in ipairs(list) do
    local a,t=pair[1],pair[2]
    local ok,v=pcall(function() return TheSim:AtlasContains(a,t) end)
    if ok and v then cache[n]={path=a,tex=t};return a,t end
    if type(resolvefilepath)=="function" then
     local good,path=pcall(resolvefilepath,a)
     if good and path then local yes,has=pcall(function() return TheSim:AtlasContains(path,t) end);if yes and has then cache[n]={path=a,tex=t};return a,t end end
    end
   end
  end
  -- Mobile atlases may become available after prefab or HUD loading.
  cache[n]={retry=GetTime()+10};return nil
 end
 local function bind(parent,n,x,y,size,tag)
  local im=parent:AddChild(I());im:SetPosition(x,y,0);im:SetClickable(false);im:Hide()
  local t=parent:AddChild(T(CHATFONT or NUMBERFONT,math.max(13,math.min(21,size*.43)),""))
  t:SetPosition(x,y,0);t:SetClickable(false);t:SetColour(.99,.88,.95,1);t:Hide()
  local function set(v)
   im:Hide();t:Hide();if not v then return end
   local names={v};for _,a in ipairs(alternatives[v] or {}) do names[#names+1]=a end
   for _,a in ipairs(names) do
    local path,tex=atlas(a)
    if path then
     local ok=pcall(function() im:SetTexture(path,tex);im:SetPosition(x,y,0);im:ScaleToSize(size,size);im:Show() end)
     if ok then return end
    end
   end
   -- Some mobile engines lack the atlas probe. In that case attempt the game's
   -- registered texture, but retain an always-visible semantic caption.
   if not TheSim.AtlasContains and type(GetInventoryItemAtlas)=="function" then
    pcall(function() local a=GetInventoryItemAtlas(v..".tex");if a then im:SetTexture(a,v..".tex");im:ScaleToSize(size*.76,size*.76);im:SetPosition(x,y+size*.12,0);im:Show() end end)
    t:SetPosition(x,y-size*.31,0)
   else t:SetPosition(x,y,0) end
   t:SetString(tag or short[v] or v:gsub("_"," "):sub(1,4):upper());t:Show()
  end
  set(n);return set
 end
 rawset(_G,"MQ4_ICON_BIND",bind)
 -- The original third-party HPB sender, chat filter, entity lookup, and
 -- lifecycle stay in place. Decorate its actual bars after each base update.
 if p._mqhpstylewatch then p._mqhpstylewatch:Cancel();p._mqhpstylewatch=nil end
 local function alive(w) return w and w.inst and w.inst:IsValid() end
 local function box(parent,r,g,b,a)
  local im=parent:AddChild(I("images/global.xml","square.tex"));im:SetClickable(false);im:SetTint(r,g,b,a);return im
 end
 local function rect(im,width,height,x,y)
  local ww=math.max(.1,width);x=x or 0;y=y or 0
  if im._mqwidth~=ww or im._mqheight~=height then im._mqwidth=ww;im._mqheight=height;im:SetSize(ww,height) end
  if im._mqx~=x or im._mqy~=y then im._mqx=x;im._mqy=y;im:SetPosition(x,y,0) end
 end
 local function tint(im,r,g,b,a)
  if im._mqr~=r or im._mqg~=g or im._mqb~=b or im._mqa~=a then im._mqr=r;im._mqg=g;im._mqb=b;im._mqa=a;im:SetTint(r,g,b,a) end
 end
 local function lerp(a,b,t) return a+(b-a)*t end
 local function clamp(v) return math.max(0,math.min(1,v)) end
 local function resetbar(b)
  if b._mqstyle and alive(b._mqstyle.root) then b._mqstyle.root:Kill() end
  b._mqstyle=nil
  for _,w in ipairs({b.g,b.f,b.t}) do if alive(w) then w:Show() end end
 end
 local function skin(b)
  if b._mqstyle and alive(b._mqstyle.root) then return b._mqstyle end
  local o={};o.root=b:AddChild(W("MQ4HPStyle"));o.root:SetClickable(false);b._mqstyle=o
  o.edge=box(o.root,.15,.08,.17,1);o.bg=box(o.root,.21,.12,.23,.94)
  b:SetClickable(false)
  o.trail=box(o.root,1,.60,.17,.92);o.fill=box(o.root,.8,.2,.1,1)
  o.highlight=box(o.root,1,1,1,.18);o.flash=box(o.root,1,1,1,0)
  o.shadow=o.root:AddChild(T(TALKINGFONT or NUMBERFONT,20,""));o.shadow:SetColour(.03,.02,.02,1);o.shadow:SetClickable(false)
  o.text=o.root:AddChild(T(TALKINGFONT or NUMBERFONT,20,""));o.text:SetColour(1,.95,.84,1);o.text:SetClickable(false)
  for _,w in ipairs({b.g,b.f,b.t}) do if alive(w) then w:Hide() end end
  return o
 end
 local function draw(R,dt)
  dt=math.min(.1,math.max(0,tonumber(dt) or .033))
  local controls=p.HUD and p.HUD.controls
  local origin=controls and controls:GetWorldPosition();local scale=controls and controls:GetScale().x
  for id,b in pairs(R.B or {}) do
   local d=p._hd and p._hd[id];local e=R.E and R.E[id]
   if alive(b) and d and d[1] and d[1]>0 and d[2] and d[3] and d[3]>0 and e and e:IsValid() then
    local o=skin(b);local goal=clamp(d[2]/d[3])
    if origin and scale and math.abs(scale)>.001 then
     local x,y,z=e.Transform:GetWorldPosition();local h=3
     if e:HasTag("epic") and e.GetPhysicsRadius then
      local ok,r=pcall(e.GetPhysicsRadius,e,0);if ok and type(r)=="number" then h=math.max(3,math.min(5.5,2.1+r)) end
     end
     local sx,sy=TheSim:GetScreenPos(x,y+h,z)
     if sx and sy then b:SetPosition((sx-origin.x)/scale,(sy-origin.y)/scale,0) end
    end
    if not o.hp then o.hp=goal;o.tail=goal;o.goal=goal;o.flashleft=0 end
    if goal<o.goal then o.tail=math.max(o.tail,o.hp,o.goal);o.hold=GetTime()+.28;o.flashleft=.23;o.healing=false
    elseif goal>o.goal then o.flashleft=.24;o.healing=true;o.tail=goal end
    o.goal=goal;o.hp=lerp(o.hp,goal,math.min(1,dt*12));if math.abs(o.hp-goal)<.0005 then o.hp=goal end
    if GetTime()>=(o.hold or 0) then o.tail=lerp(o.tail,goal,math.min(1,dt*3.5)) end
    if math.abs(o.tail-goal)<.0005 then o.tail=goal end;o.tail=math.max(o.hp,o.tail);o.flashleft=math.max(0,o.flashleft-dt)
    local boss=e:HasTag("epic")
    local width=boss and 138 or 96;local height=boss and 11 or 8
    local red,green,blue
    if d[1]==1 then red,green,blue=.30,.66,1
    elseif d[1]==2 then red,green,blue=.31,.84,.40
    elseif d[1]==3 then red,green,blue=.69,.70,.65
    else
     if goal>.5 then local t=(goal-.5)*2;red,green,blue=lerp(.98,.29,t),lerp(.75,.78,t),.20
     else local t=goal*2;red,green,blue=.98,lerp(.13,.75,t),.16 end
    end
    if goal<=.25 and d[1]>=4 then
     local pulse=.75+.25*math.sin(GetTime()*7)
     tint(o.edge,.86,.12+.12*pulse,.08,1)
    elseif d[1]==5 then tint(o.edge,.69,.19,.12,1)
    elseif boss then tint(o.edge,.68,.48,.21,1)
    else tint(o.edge,.42,.26,.40,1) end
    rect(o.edge,width+4,height+4);rect(o.bg,width,height)
    rect(o.trail,width*o.tail,height,-width/2+width*o.tail/2,0)
    rect(o.fill,width*o.hp,height,-width/2+width*o.hp/2,0);tint(o.fill,red,green,blue,1)
    rect(o.highlight,width*o.hp,math.max(1,height*.23),-width/2+width*o.hp/2,height*.32)
    rect(o.flash,width,height);if o.healing then tint(o.flash,.58,1,.56,o.flashleft*.9) else tint(o.flash,1,.83,.63,o.flashleft*1.25) end
    local txt=tostring(d[2]).."/"..tostring(d[3]);if o.label~=txt then o.label=txt;o.text:SetString(txt);o.shadow:SetString(txt) end
    if o.layouth~=height then o.layouth=height;o.text:SetPosition(0,height/2+14,0);o.shadow:SetPosition(1,height/2+13,0) end
    local critical=goal<=.25 and d[1]>=4;if o.critical~=critical then o.critical=critical;if critical then o.text:SetColour(1,.49,.35,1) else o.text:SetColour(1,.95,.84,1) end end
   end
  end
 end
 local function attach()
  if ThePlayer~=p or not p:IsValid() or not p.HUD or not p.HUD.controls then return end
  local R=p.HUD.controls.hpb
  if not alive(R) or type(R.OnUpdate)~="function" then return end
  if R._mqhpwrapper and R.OnUpdate==R._mqhpwrapper then
   if R._mqhpversion==21 then return end
   if R._mqhpbase then R.OnUpdate=R._mqhpbase else return end
  end
  local base=R.OnUpdate
  if R._mqhpfailed==base then return end
  local wrapper=function(self,dt)
   base(self,dt)
   -- Base positions are calculated with an old HUD origin/scale. Refresh them
   -- using the current layout after screen rotation or HUD scaling.
   local ok,err=pcall(draw,R,dt)
   if not ok then
    R._mqhpfailed=base
    R.OnUpdate=base
    for _,b in pairs(R.B or {}) do if alive(b) then pcall(resetbar,b) end end
    if not R._mqhperror then R._mqhperror=true;Networking_SystemMessage("HP Bars style: "..tostring(err)) end
   end
  end
  R._mqhpbase=base;R._mqhpversion=21;R._mqhpwrapper=wrapper;R.OnUpdate=wrapper
 end
 p._mqhpstylewatch=p:DoPeriodicTask(1,function() if ThePlayer~=p then if p._mqhpstylewatch then p._mqhpstylewatch:Cancel();p._mqhpstylewatch=nil end;return end;pcall(attach) end,0)
end
local s=[====[
-- R46: shared, versioned HUD snapshot and incremental opacity.
local function installOpacity(p)
 if not p or not p.HUD or not p:IsValid() then return end
 if p._mq45opacity and p._mq45opacity.task then return end
 local S={tracked=setmetatable({},{__mode="v"}),nodes=setmetatable({},{__mode="k"})};p._mq45opacity=S
 local function valid(w) return type(w)=="table" and w.inst and w.inst.IsValid and w.inst:IsValid() and type(w.SetFadeAlpha)=="function" end
 local function apply(key,w,a,force)
  if not valid(w) then return false end
  a=math.max(.15,math.min(1,tonumber(a) or 1))
  local now=GetTime();local seen={};local applied=0
  local function walk(v,depth)
   if depth>40 or seen[v] or not valid(v) then return end;seen[v]=true
   local c=v.tint or v.colour;local old=S.nodes[v];local show=v.shown~=false
   if force or not old or old.a~=a or old.c~=c or old.show~=show or now-old.at>=2 then
    local ok=pcall(v.SetFadeAlpha,v,a,true)
    -- Some legacy text widgets omit the fourth color component.
    if not ok and type(c)=="table" and c[1] and c[2] and c[3] and v.can_fade_alpha~=false then
     ok=pcall(function()
      local alpha=(tonumber(c[4]) or 1)*a
      if v.inst.TextWidget then v.inst.TextWidget:SetColour(c[1],c[2],c[3],alpha)
      elseif v.inst.ImageWidget then v.inst.ImageWidget:SetTint(c[1],c[2],c[3],alpha)
      else error("no visual component") end
     end)
    end
    if ok then S.nodes[v]={a=a,c=c,show=show,at=now};applied=applied+1 end
   else applied=applied+1 end
   for child in pairs(v.children or {}) do walk(child,depth+1) end
  end
  walk(w,0)
  if applied==0 then return false end
  w.MW_alpha=a;S.tracked[key]=w;return true
 end
 local function chatTarget(screen,id)
  if id=="Fig" and valid(screen.MW_bb) then return screen.MW_bb end
  if valid(screen[id]) then return screen[id] end
  if id~="Day" and id~="Close" and id~="Fig" then return nil end
  local seen={}
  local function find(v,depth)
   if type(v)~="table" or depth>14 or seen[v] then return end;seen[v]=true
   if valid(v) then
    local ok,t=pcall(function()
     if v.GetText then local q=v:GetText();if q and q~="" then return tostring(q) end end
     local count,first=0,""
     for c in pairs(v.children or {}) do count=count+1;local q=c.GetString and c:GetString() or c.GetText and c:GetText();if q and first=="" then first=tostring(q) end end
     return count<=2 and first or ""
    end)
    if (id=="Fig" and v.name=="MW_bb") or (ok and ((id=="Day" and t:match("^Day%s*$")) or (id=="Close" and (t:lower()=="close" or t=="Закрыть")))) then return v end
   end
   for c in pairs(v.children or {}) do local hit=find(c,depth+1);if hit then return hit end end
  end
  return find(screen.root or screen,0)
 end
 local function resolve(key)
  local w
  if key:sub(1,2)=="C." then
   w=p.HUD and p.HUD.controls
   for part in key:sub(3):gmatch("[^.]+") do if type(w)~="table" then w=nil;break end;w=w[part] end
  elseif key:sub(1,5)=="Chat." then
   local cached=S.tracked[key];if valid(cached) then return cached end
   local id=key:sub(6)
   for _,screen in pairs(TheFrontEnd.screenstack or {}) do
    if type(screen)=="table" and tostring(screen.name or ""):lower():find("chat",1,true) then
     w=chatTarget(screen,id);if valid(w) then break end
    end
   end
  else
   local parent,idx=key:match("^([^[]+)%[([^%]]+)%]$")
   if parent and type(p[parent])=="table" then w=p[parent][tonumber(idx) or idx] else w=p[key] end
  end
  if valid(w) then return w end
 end
 local function refresh()
  if ThePlayer~=p or not p:IsValid() or p._mq45opacity~=S then
   if S.task then S.task:Cancel();S.task=nil end;return
  end
  if not rawget(_G,"MQ45_OPACITY_READY") then return end
  local edit=rawget(_G,"MW_BP_SCREEN");local dirty=edit and edit.dirty or {}
  local saved=rawget(_G,"MW_BP_ALPHA") or {}
  for key,a in pairs(saved) do
   if not dirty[key] then local w=resolve(key);if w then apply(key,w,a,false) end end
  end
  for key,d in pairs(dirty) do if d.a and valid(d.w) then apply(key,d.w,d.a,false) end end
  -- Restore 100% once when an override is deleted, including after a cancelled preview.
  for key,w in pairs(S.tracked) do
   if not saved[key] and not dirty[key] then
    if valid(w) and w.MW_alpha~=1 then apply(key,w,1,true) end
    S.tracked[key]=nil
   end
  end
 end
 rawset(_G,"MQ45_OPACITY_APPLY",function(key,w,a) return apply(key,w,a,true) end)
 rawset(_G,"MQ45_OPACITY_REFRESH",refresh)
 rawset(_G,"MQ46_LAYOUT_SAVE",function(pos,sc,alpha,done)
  if ThePlayer~=p or not p:IsValid() or p._mq45opacity~=S or rawget(_G,"MQ4_BOOT_TOKEN") or S.backupBusy then done(false,"Настройки недоступны во время обновления или резервной записи");return end
  if S.layoutInFlight then done(false,"Предыдущая запись ещё не подтверждена");return end
  local json=require("json");local body=json.encode({version=1,pos=pos,scale=sc,alpha=alpha})
  if type(body)~="string" then done(false,"Не удалось сформировать настройки");return end
  local token={};S.layoutInFlight=token;local finished=false;local confirmed=false
  local function finish(ok,why)
   if finished then return end;finished=true
   if token.timer then token.timer:Cancel();token.timer=nil end
   if not token.waiting then if S.layoutInFlight==token then S.layoutInFlight=nil end end
   done(ok,why)
  end
  token.waiting=true
  token.timer=p:DoTaskInTime(15,function()
   if confirmed then finish(true,"HUD сохранён; старая копия не подтверждена")
   else finish(false,"Нет подтверждения записи; повтори после ответа или перезайди") end
  end)
  local function written(ok)
   token.waiting=false
   if finished then
    if S.layoutInFlight==token then S.layoutInFlight=nil end
    if ok~=false then local f=rawget(_G,"MQ193_LOG");if f then f("HUD","Получено позднее подтверждение; повтори сохранение для актуальной раскладки") end end
    return
   end
   if ok==false then finish(false,"Не удалось записать настройки HUD");return end
   confirmed=true
   local pl,sl,al={},{},{}
   for k,v in pairs(pos) do if v and v.x and v.y then pl[#pl+1]=string.format("%s=%.3f,%.3f",k,v.x,v.y) end end
   for k,v in pairs(sc) do if type(v)=="number" and v>0 then sl[#sl+1]=string.format("%s=%.3f",k,v) end end
   for k,v in pairs(alpha) do if type(v)=="number" and v<1 then al[#al+1]=string.format("%s=%.3f",k,v) end end
   table.sort(pl);table.sort(sl);table.sort(al)
   local writes={{"mw_bp_pos",table.concat(pl,"\n")},{"mw_bp_mult",table.concat(sl,"\n")},{"mw_bp_alpha",table.concat(al,"\n")}}
   local failed=false
   local function mirror(i)
    if finished then return end
    if i>#writes then finish(true,failed and "HUD сохранён; старая копия записана не полностью" or nil);return end
    token.waiting=true
    local settled=false
    local function step(ok2)
     if settled then return end;settled=true;token.waiting=false
     if finished then if S.layoutInFlight==token then S.layoutInFlight=nil end;return end
     if ok2==false then failed=true end;mirror(i+1)
    end
    local yes=pcall(TheSim.SetPersistentString,TheSim,writes[i][1],writes[i][2],false,step)
    if not yes then step(false) end
   end
   mirror(1)
  end
  local yes=pcall(TheSim.SetPersistentString,TheSim,"mw_bp_layout_r46",body,false,written)
  if not yes and not finished then token.waiting=false;finish(false,"Ошибка записи настроек") end
 end)
 local function snapshot()
  return require("json").encode({version=1,pos=rawget(_G,"MW_BP_POS") or {},scale=rawget(_G,"MW_BP_SCALE") or {},alpha=rawget(_G,"MW_BP_ALPHA") or {}})
 end
 local function locked() return ThePlayer~=p or not p:IsValid() or p._mq45opacity~=S or rawget(_G,"MW_BP_SCREEN") or rawget(_G,"MQ4_HUD_SAVING") or rawget(_G,"MQ4_BOOT_TOKEN") or S.layoutInFlight or S.backupBusy end
 local function validate(data)
  if type(data)~="string" or #data>100000 then return nil end
  local yes,t=pcall(function() return require("json").decode(data) end)
  if not yes or type(t)~="table" or t.version~=1 or type(t.pos)~="table" or type(t.scale)~="table" or type(t.alpha)~="table" then return nil end
  local pos,sc,alpha={},{},{}
  local function finite(v) return type(v)=="number" and v==v and math.abs(v)<1000000 end
  local function keyok(k) return type(k)=="string" and #k<=128 and (k:match("^_[%w_]+$") or k:match("^_[%w_]+%[[%w_]+%]$") or k:match("^C%.[%w_.]+$") or k:match("^Chat%.[%w_.]+$")) end
  for k,v in pairs(t.pos) do if not keyok(k) or type(v)~="table" or not finite(v.x) or not finite(v.y) then return nil end;pos[k]={x=v.x,y=v.y} end
  for k,v in pairs(t.scale) do if not keyok(k) or not finite(v) or v<.35 or v>2.5 then return nil end;sc[k]=v end
  for k,v in pairs(t.alpha) do if not keyok(k) or not finite(v) or v<.15 or v>1 then return nil end;if v<1 then alpha[k]=v end end
  return pos,sc,alpha
 end
 local function notice(msg) print("QoL R49: "..tostring(msg)) end
 local function import(data)
  if locked() then notice("Закрой редактор и дождись завершения записи");return false end
  local pos,sc,alpha=validate(data)
  if not pos then notice("Некорректная резервная копия");return false end
  local oldpos,oldsc,oldalpha=rawget(_G,"MW_BP_POS") or {},rawget(_G,"MW_BP_SCALE") or {},rawget(_G,"MW_BP_ALPHA") or {}
  rawset(_G,"MQ4_HUD_SAVING",true)
  local ok,err=pcall(rawget(_G,"MQ46_LAYOUT_SAVE"),pos,sc,alpha,function(saved,why)
   rawset(_G,"MQ4_HUD_SAVING",nil)
   if not saved then notice(why or "Не удалось восстановить");return end
   rawset(_G,"MW_BP_POS",pos);rawset(_G,"MW_BP_SCALE",sc);rawset(_G,"MW_BP_ALPHA",alpha)
   local keys={}
   for _,t in ipairs({oldpos,oldsc,oldalpha,pos,sc,alpha}) do for key in pairs(t) do keys[key]=true end end
   for key in pairs(keys) do local w=resolve(key)
    if valid(w) then pcall(function()
     local q=pos[key] or (oldpos[key] and w.MW_defaultpos);if q then w:SetPosition(q.x,q.y,0) end
     local m=sc[key] or (oldsc[key] and 1)
     if m then
      local base=w.MW_bs or (type(w.normal_scale)=="table" and w.normal_scale[1]) or w:GetScale().x
      if not w.MW_bs then w.MW_bs=base end
      local v=base*m
      if type(w.normal_scale)=="table" then local fr=1;if type(w.focus_scale)=="table" and w.normal_scale[1]~=0 then fr=w.focus_scale[1]/w.normal_scale[1] end;w.normal_scale={v,v,v};if type(w.focus_scale)=="table" then w.focus_scale={v*fr,v*fr,v*fr} end end
      w.MW_mult=m;w:SetScale(v,v,v)
     end
     if alpha[key] or oldalpha[key] then apply(key,w,alpha[key] or 1,true) end
    end) end
   end
   notice(why or "Раскладка восстановлена")
  end)
  if not ok then rawset(_G,"MQ4_HUD_SAVING",nil);notice(err);return false end
  return true
 end
 rawset(_G,"MQ47_LAYOUT_EXPORT",function()
  if locked() then notice("Закрой редактор");return end
  local data=snapshot();print(data);return data
 end)
 rawset(_G,"MQ47_LAYOUT_IMPORT",import)
 rawset(_G,"MQ49_RESET_HUD",function()
  if locked() then notice("Закрой редактор и дождись завершения записи");return false end
  local pos,sc,alpha={},{},{}
  for k,v in pairs(rawget(_G,"MW_BP_POS") or {}) do pos[k]=v end
  for k,v in pairs(rawget(_G,"MW_BP_SCALE") or {}) do sc[k]=v end
  for k,v in pairs(rawget(_G,"MW_BP_ALPHA") or {}) do alpha[k]=v end
  for _,key in ipairs({"_mq4store","_mq4auto_speed","_mq4auto_fishing","_mq4auto_heal","_mq4localgather","_mq4localday","_mq4locallocalburn"}) do pos[key]=nil;sc[key]=nil end
  return import(require("json").encode({version=1,pos=pos,scale=sc,alpha=alpha}))
 end)
 rawset(_G,"MQ47_BACKUP",function()
  if locked() then notice("Закрой редактор");return end
  local body=snapshot();local token={};S.backupBusy=token
  p:DoTaskInTime(15,function() if S.backupBusy==token then notice("Запись резервной копии не подтверждена; дождись ответа или перезайди") end end)
  local ok,err=pcall(TheSim.SetPersistentString,TheSim,"mq47_hud_backup",body,false,function(ok2)
   if S.backupBusy~=token then return end;S.backupBusy=nil
   notice(ok2==false and "Не удалось сохранить резервную копию" or "Резервная копия HUD сохранена")
  end)
  if not ok then S.backupBusy=nil;notice(err) end
 end)
 rawset(_G,"MQ47_RESTORE",function()
  if locked() then notice("Закрой редактор");return end
  S.backupBusy=true
  local token={};S.backupRead=token
  p:DoTaskInTime(12,function() if S.backupRead==token then S.backupRead=nil;S.backupBusy=nil;notice("Нет ответа при чтении резервной копии") end end)
  local yes,err=pcall(TheSim.GetPersistentString,TheSim,"mq47_hud_backup",function(ok,data)
   if S.backupRead~=token then return end;S.backupRead=nil;S.backupBusy=nil
   if ok and data then import(data) else notice("Нет резервной копии HUD") end
  end)
  if not yes then S.backupRead=nil;S.backupBusy=nil;notice(err) end
 end)
 if not rawget(_G,"MQ45_OPACITY_READY") then
  TheSim:GetPersistentString("mw_bp_alpha",function(ok,data)
   if ThePlayer~=p or p._mq45opacity~=S then return end
   local t={}
   if ok and type(data)=="string" then for l in data:gmatch("[^\n]+") do
    local k,v=l:match("^([^=]+)=([%d%.]+)$");v=tonumber(v)
    if k and v then t[k]=math.max(.15,math.min(1,v)) end
   end end
   rawset(_G,"MW_BP_ALPHA",t);rawset(_G,"MQ45_OPACITY_READY",true);refresh()
  end)
 end
 S.task=p:DoPeriodicTask(.35,function() local ok,e=pcall(refresh);if not ok and not S.reported then S.reported=true;local f=rawget(_G,"MQ193_LOG");if f then f("HUD",tostring(e)) end end end,0)
end
installOpacity(rawget(_G,"ThePlayer"))
-- R44 coordinator: only selects priority, never sends gameplay actions.
local labels={store="Склад",kitchen="Кухня",farm="Огород",till="Вспашка",heal="Лечение",fishing="Рыбалка",menu="Меню",speed="Скорость"}
local function owner(p)
 if not p or not p:IsValid() then return nil end
 local w,k,f=p._mqstore,p._mqkitchen,p._mq7
 local a=p._mq178r or {};local h,fish=a.heal,a.fishing
 -- An already-issued transfer must be observed before another module takes over.
 if w and w.active and w.pending then return "store" end
 if k and k.active and k.pending then return "kitchen" end
 if h and h.active and h.wait then return "heal" end
 -- Finish an active fishing sequence; healing cannot eat while the rod is cast.
 if fish and fish.active and (fish.engaged or fish.line or fish.castdeadline or fish.collect or fish.equipwait or fish.wait) then return "fishing" end
 -- Never reserve the queue for characters whose existing healer refuses to serve.
 if h and h.active and p.prefab~="warly" and p.prefab~="wormwood" and h.status~="No fresh healing food" then
  local hp=p.replica and p.replica.health
  if hp and hp.GetPercent then
   local ok,v=pcall(hp.GetPercent,hp)
   if ok and type(v)=="number" and (v<=.35 or (h.healing and v<.7)) then return "heal" end
  end
 end
 if w and w.active then return "store" end
 if k and (k.active or k.options or k.guideOpen) then return "kitchen" end
 if f and f.farmoptions then return "farm" end
 if f and f.tilling then return "till" end
 if f and (f.farmmode or 0)>0 and not f.smartidle then return "farm" end
 return nil
end
local function allow(p,key,manual)
 if not p or ThePlayer~=p or not p:IsValid() or not p.HUD then return false,"Нет игрока" end
 if p._mqpause then return false,"Пауза" end
 if p:HasTag("playerghost") then return false,"Призрак" end
 if rawget(_G,"MW_BP_SCREEN") or TheFrontEnd:GetActiveScreen()~=p.HUD then return false,"Меню открыто" end
 if manual then
  local pc=p.components and p.components.playercontroller
  local inv=p.replica and p.replica.inventory
  if not pc or not inv or pc.directwalking or pc.dragwalking or pc.placer or pc.deployplacer or inv:GetActiveItem() then return false,"Ручное управление" end
 end
 local current=owner(p)
 if current and current~=key then
  -- Lighting and refuelling may run between farming actions (native idle checks remain).
  if (key=="light" or key=="fuel") and (current=="farm" or current=="till") then return true end
  return false,"Занято: "..(labels[current] or current)
 end
 return true
end
rawset(_G,"MQ44_OWNER",owner);rawset(_G,"MQ44_ALLOW",allow)
rawset(_G,"MQ44_LABELS",labels)
-- R47: local presentation policy, never changes automation flags.
local function installProfiles(p)
 if not p or not p.HUD or not p:IsValid() then return end
 if p._mq47profile and p._mq47profile.task then return end
 local S={prefs={},hooks=setmetatable({},{__mode="k"}),ready=false,lastfight=-100,hidden=0}
 p._mq47profile=S
 local modes={minimal="Minimal",smart="Smart",advanced="Advanced",custom="Custom"}
 local keys={
  _mq4store="store",_mq4kitchen="kitchen",_mq4kitchenpanel="kitchen",_mq4recipeguide="kitchen",
  _mq4farmtill="till",_mq4farmfarm="farm",_mq4farmcrop="info",_mq4farmsmartpot="info",_mq4farmbook="info",
  _mq4beef2="info",_mq4mountstats="info",_mq4cook2="info",_mq4fire="info",_mq4buff="info",_mq4ride="info",
  _mq4locallocalburn="info",_mq4localday="info",_mq4localgather="gather",
  _mq4auto_speed="speed",_mq4auto_heal="heal",_mq4auto_fishing="fishing"
 }
 local combatInfo={_mq4buff=true,_mq4fire=true,_mq4auto_speed=true,_mq4auto_heal=true}
 -- Context-sensitive widgets own visibility; the profile may suppress but cannot open them.
 local contextManaged={_mq4store=true,_mq4kitchen=true,_mq4kitchenpanel=true,_mq4recipeguide=true,_mq4farmtill=true,_mq4farmfarm=true,_mq4farmcrop=true,_mq4farmsmartpot=true,_mq4farmbook=true}
 local function profileBlocked(mode,customHidden,group,isActive,battle,fight,keepCombat)
  if isActive or group=="gather" then return false end
  if mode=="custom" and customHidden then return true end
  if mode=="minimal" and group=="info" and not keepCombat then return true end
  return battle and fight and not keepCombat or false
 end
 local function valid(w) return type(w)=="table" and w.inst and w.inst.IsValid and w.inst:IsValid() and type(w.Show)=="function" and type(w.Hide)=="function" end
 local function current()
  local name=tostring(p.prefab or "default")
  if not S.prefs[name] then S.prefs[name]={mode="smart",hide={}} end
  return S.prefs[name]
 end
 local function active(group)
  local f=p._mq7;local k=p._mqkitchen;local w=p._mqstore;local a=p._mq178r or {}
  if group=="store" then return w and (w.active or w.pending) end
  if group=="kitchen" then return k and (k.active or k.options or k.guideOpen or k.pending) end
  if group=="till" then return f and f.tilling end
  if group=="farm" then return f and ((f.farmmode or 0)>0 or f.farmoptions) end
  if group=="gather" then return true end -- Its running mode is private to the module.
  return a[group] and a[group].active
 end
 local function threat()
  if p:HasTag("playerghost") then S.lastfight=-100;return false end
  local attack=p:HasTag("attack") or (p.sg and p.sg:HasStateTag("attack"))
  local action=p.GetBufferedAction and p:GetBufferedAction()
  if action and ACTIONS and action.action==ACTIONS.ATTACK then attack=true end
  local c=p.replica and p.replica.combat
  local e=c and c.GetTarget and c:GetTarget()
  if e and e:IsValid() and p:GetDistanceSqToInst(e)<=36 then
   local ec=e.replica and e.replica.combat
   if ec and ec.GetTarget and ec:GetTarget()==p then attack=true end
  end
  local now=GetTime()
  if attack then S.lastfight=now end
  return now-S.lastfight<5
 end
 local function suppressed(key)
  if rawget(_G,"MW_BP_SCREEN") or not S.ready then return false end
  local group=keys[key];if not group then return false end
  local pref=current();local battle=pref.combat
  if battle==nil then battle=pref.mode~="advanced" end
  return profileBlocked(pref.mode,pref.hide[key],group,active(group),battle,S.fight,combatInfo[key])
 end
 local function apply(w,h)
  if not valid(w) then return end
  local block=suppressed(h.key)
  if block then
   if w.shown~=false then h.wanted=true;h.hide(w) end
   h.blocked=true
  elseif h.blocked then
   h.blocked=false
   if not contextManaged[h.key] and (w._mq4present==true or (w._mq4present==nil and h.wanted) or rawget(_G,"MW_BP_SCREEN")) and w.shown==false then h.show(w) end
  end
 end
 local function attach(key,w)
  if not valid(w) then return end
  local h=S.hooks[w]
  if not h then
   h={key=key,show=w.Show,hide=w.Hide,wanted=w.shown~=false};S.hooks[w]=h
   h.sw=function(self,...)
    h.wanted=true
    if h.key=="_mq4store" and self._mq4present~=true and not rawget(_G,"MW_BP_SCREEN") then h.wanted=false;if self.shown~=false then return h.hide(self) end;return end
    if suppressed(h.key) then h.blocked=true;if self.shown~=false then return h.hide(self) end;return end
    h.blocked=false;return h.show(self,...)
   end
   h.hw=function(self,...) h.wanted=false;return h.hide(self,...) end
   w.Show=h.sw;w.Hide=h.hw
  end
  apply(w,h)
 end
 local function refresh()
  if ThePlayer~=p or not p:IsValid() or p._mq47profile~=S then
   if S.stop then S.stop() end;return
  end
  S.fight=threat();local n=0
  for key in pairs(keys) do local w=p[key];if valid(w) then attach(key,w);local h=S.hooks[w];if h and h.blocked then n=n+1 end end end
  S.hidden=n
 end
 S.stop=function()
  if S.task then S.task:Cancel();S.task=nil end
  for w,h in pairs(S.hooks) do
   if valid(w) then
    if w.Show==h.sw then w.Show=h.show end
    if w.Hide==h.hw then w.Hide=h.hide end
    if h.blocked and not contextManaged[h.key] and (w._mq4present==true or (w._mq4present==nil and h.wanted)) then pcall(h.show,w) end
   end
  end
  S.hooks={}
 end
 local function log(msg) local f=rawget(_G,"MQ193_LOG");if f then f("HUD profile",msg) end end
 local save
 save=function()
  if not S.ready then return false end
  S.dirty=true
  if S.saving then return true end
  S.dirty=false;local token={};S.saving=token
  local ok,body=pcall(function() return require("json").encode(S.prefs) end)
  if not ok or type(body)~="string" then S.saving=nil;S.dirty=true;log("Ошибка формирования профилей");return false end
  local function done(written)
   if S.saving~=token or p._mq47profile~=S then return end
   S.saving=nil
   if written==false then S.dirty=true;log("Профиль не записан; повтори изменение");return end
   if S.dirty then save() end
  end
  local yes=pcall(TheSim.SetPersistentString,TheSim,"mq47_hud_profiles",body,false,done)
  if not yes then done(false);return false end
  p:DoTaskInTime(12,function() if S.saving==token then S.dirty=true;log("Нет подтверждения записи профиля; новые записи ждут завершения старой") end end)
  return true
 end
 local function setMode(mode)
  if ThePlayer~=p or p._mq47profile~=S or rawget(_G,"MQ4_BOOT_TOKEN") then return false,"Дождись завершения обновления" end
  if not S.ready then return false,"Профили ещё загружаются" end
  if not modes[mode] then return false,"Неизвестный профиль" end
  current().mode=mode;local ok=save();pcall(refresh);return ok,"Профиль "..modes[mode]..(ok and "" or " • не записан")
 end
 rawset(_G,"MQ47_PROFILE",function(mode)
  if mode==nil then return current().mode end
  return setMode(tostring(mode):lower())
 end)
 rawset(_G,"MQ47_CUSTOM_HIDDEN",function(key) return current().hide[key]==true end)
 rawset(_G,"MQ47_CUSTOM_TOGGLE",function(key)
  if ThePlayer~=p or p._mq47profile~=S or rawget(_G,"MQ4_BOOT_TOKEN") then return false,"Дождись завершения обновления" end
  if not S.ready then return false,"Профили ещё загружаются" end
  if not keys[key] or keys[key]=="gather" then return false,"Этот элемент остаётся доступным" end
  local q=current();q.mode="custom";q.hide[key]=not q.hide[key] or nil;local ok=save();pcall(refresh)
  return ok,not ok and "Не удалось записать профиль" or q.hide[key] and "Скрыт в Custom (активные задачи видны)" or "Показан в Custom"
 end)
 rawset(_G,"MQ47_COMBAT",function(on)
  local q=current();local b=q.combat;if b==nil then b=q.mode~="advanced" end
  if on==nil then return b end
  if ThePlayer~=p or p._mq47profile~=S or rawget(_G,"MQ4_BOOT_TOKEN") then return false,"Дождись завершения обновления" end
  if not S.ready then return false,"Профили ещё загружаются" end
  q.combat=not not on;local ok=save();pcall(refresh);return ok,not ok and "Не удалось записать профиль" or nil
 end)
 rawset(_G,"MQ47_HUD_STATUS",function()
  local q=current();return modes[q.mode],S.fight==true,S.hidden,S.ready
 end)
 TheSim:GetPersistentString("mq47_hud_profiles",function(ok,data)
  if ThePlayer~=p or p._mq47profile~=S then return end
  if ok and type(data)=="string" then
   local yes,t=pcall(function() return require("json").decode(data) end)
   if yes and type(t)=="table" then
    for name,q in pairs(t) do
     if type(name)=="string" and type(q)=="table" and modes[q.mode] then
      local v={mode=q.mode,hide={}}
      if type(q.combat)=="boolean" then v.combat=q.combat end
      if type(q.hide)=="table" then for key,h in pairs(q.hide) do if keys[key] and h==true then v.hide[key]=true end end end
      S.prefs[name]=v
     end
    end
   end
  end
  S.ready=true;pcall(refresh)
 end)
 p:DoTaskInTime(12,function() if not S.ready and p._mq47profile==S then log("Нет ответа при загрузке профилей; настройки защищены до повторной установки") end end)
 S.task=p:DoPeriodicTask(.35,function() local ok,e=pcall(refresh);if not ok and not S.reported then S.reported=true;log(tostring(e)) end end,0)
end
installProfiles(rawget(_G,"ThePlayer"))
return function(k,on,restoreoff)
if k=="autopanel" then return end
-- Old saved macros must not reactivate retired features.
if ({range=true,armor=true,rarity=true,memory=true,forest=true,abigail=true})[k] then return end
if k=="menu" then
if rawget(_G,"MQ4_BOOT_TOKEN") then return end
local menuplayer=ThePlayer
if not menuplayer or not menuplayer.HUD or TheFrontEnd:GetActiveScreen()~=menuplayer.HUD then return end
local current=rawget(_G,"MW_CSS_INSTANCE")
if current and current.inst and current.inst:IsValid() then if TheFrontEnd:GetActiveScreen()==current then return end;pcall(function() current:Kill() end) end
rawset(_G,"MW_CSS_INSTANCE",nil)
local bp=rawget(_G,"MW_BP_SCREEN");if bp and bp.inst and bp.inst:IsValid() then return end;if bp then rawset(_G,"MW_BP_SCREEN",nil) end
local pending=rawget(_G,"MQ4_MENU_PENDING")
local stamp=type(pending)=="table" and pending.time or pending
if type(stamp)=="number" and GetTime()-stamp<10 then return end
if rawget(_G,"MW_CSS_OPENING") and rawget(_G,"MQ4_SAFE_OPEN_TICKET") then return end
rawset(_G,"MW_BP_OPENING",false);rawset(_G,"MW_CSS_OPENING",false)
local menustamp={time=GetTime()};rawset(_G,"MQ4_MENU_PENDING",menustamp)
rawset(_G,"MW_CSS_OPENING",false)
local function menuFail(e)
 if rawget(_G,"MQ4_MENU_PENDING")==menustamp then rawset(_G,"MQ4_MENU_PENDING",nil) end
 rawset(_G,"MW_CSS_OPENING",false);local log=rawget(_G,"MQ193_LOG");if log then log("Меню",tostring(e)) end
 Networking_SystemMessage("QoL меню: "..tostring(e));local recover=rawget(_G,"MQ4_MENU_FALLBACK");if recover and ThePlayer==menuplayer and TheFrontEnd:GetActiveScreen()==menuplayer.HUD then pcall(recover) end
end
local function readMenu(cb)
 local cache=rawget(_G,"MQ4_MODULE_CACHE");if cache and type(cache.mq187_menu)=="string" then cb(true,cache.mq187_menu);return end
 local done=false;local function finish(ok,data) if done then return end;done=true;cb(ok,data) end
 menuplayer:DoTaskInTime(5,function() if not done then finish(false,nil) end end)
 local ok,e=pcall(function() TheSim:GetPersistentString("mq187_menu",finish) end);if not ok then finish(false,nil) end
end
local function patchMover(body)
if body:find("QoL Air editor R20",1,true) then return body end
local function swap(a,b)
local result,n=body:gsub(a,function() return b end,1)
if n~=1 then return false end
body=result;return true
end
if not swap("local PRETTY = {",'local PRETTY = {\n["_mq4menu"]="Меню QoL",["_mq4kitchen"]="Умная кухня",["_mq4store"]="Умный склад",["_mq4beef2"]="Бифало",["_mq4cook2"]="Казан",["_mq4fire"]="Горение",["_mq4buff"]="Эффекты",["_mq4ride"]="Езда верхом",["_mq4locallocalburn"]="Таймер света",["_mq4localday"]="Сутки",["_mq4localgather"]="Автосбор",["_mq4farmtill"]="Вспашка",["_mq4farmfarm"]="Автоогород",["_mq4farmcrop"]="Справочник семян",["_mq4farmsmartpot"]="Подбор рецептов",["_mq4farmbook"]="Рецепты Варли",["_mq4auto_speed"]="Скорость",["_mq4auto_fishing"]="Рыбалка",["_mq4auto_heal"]="Автолечение",') then return nil end
if not swap("local ALLOW_PREFIX = {","local ALLOW_PREFIX = {\n_mq4menu=true,_mq4kitchen=true,_mq4store=true,_mq4beef2=true,_mq4cook2=true,_mq4fire=true,_mq4buff=true,_mq4ride=true,_mq4locallocalburn=true,_mq4localday=true,_mq4localgather=true,_mq4farmtill=true,_mq4farmfarm=true,_mq4farmcrop=true,_mq4farmsmartpot=true,_mq4farmbook=true,_mq4auto_speed=true,_mq4auto_fishing=true,_mq4auto_heal=true,") then return nil end
if not swap("if not P then return out end",[==[
if not P then return out end
-- Direct registration, bypass the original button-like filter.
add("_mq4menu",P._mq4menu,true)
add("_mq4kitchen",P._mq4kitchen,true)
add("_mq4store",P._mq4store,true)
add("_mq4beef2", P._mq4beef2, true)
add("_mq4cook2", P._mq4cook2, true)
add("_mq4fire",P._mq4fire,true)
add("_mq4buff",P._mq4buff,true)
add("_mq4ride",P._mq4ride,true)
add("_mq4locallocalburn",P._mq4locallocalburn,true)
add("_mq4localday",P._mq4localday,true)
add("_mq4localgather",P._mq4localgather,true)
add("_mq4farmtill",P._mq4farmtill,true)
add("_mq4farmfarm",P._mq4farmfarm,true)
add("_mq4farmcrop",P._mq4farmcrop,true)
add("_mq4farmsmartpot",P._mq4farmsmartpot,true)
add("_mq4farmbook",P._mq4farmbook,true)
add("_mq4auto_speed",P._mq4auto_speed,true)
add("_mq4auto_fishing",P._mq4auto_fishing,true)
add("_mq4auto_heal",P._mq4auto_heal,true)
]==]) then return nil end
if not swap("self.targets = collect%({ includeChat = false }%)",[==[
local qp=rawget(_G,"ThePlayer")
if qp then for _,key in ipairs({"_mq4store","_mq4kitchen","_mq4beef2","_mq4cook2","_mq4fire","_mq4buff","_mq4ride","_mq4locallocalburn","_mq4localday","_mq4localgather","_mq4farmtill","_mq4farmfarm","_mq4farmcrop","_mq4farmsmartpot","_mq4farmbook","_mq4auto_speed","_mq4auto_fishing","_mq4auto_heal"}) do local w=qp[key];if w and w.inst and w.inst:IsValid() then w:Show() end end end
self.targets = collect({ includeChat = false })
]==]) then return nil end
if not swap("local tt = tintTargetOf%(w%)%s+if tt then%s+h%.tintTarget = tt",[==[
local tt = (not label:match("^_mq4")) and tintTargetOf(w) or nil
if tt then
h.tintTarget = tt]==]) then return nil end
if not swap("if BP%._base%.OnDestroy then BP%._base%.OnDestroy%(self%) end",[==[
local qp=rawget(_G,"ThePlayer")
if qp then for _,key in ipairs({"_mq4store","_mq4kitchen","_mq4beef2","_mq4cook2","_mq4fire","_mq4buff","_mq4ride","_mq4locallocalburn","_mq4localday","_mq4localgather","_mq4farmtill","_mq4farmfarm","_mq4farmcrop","_mq4farmsmartpot","_mq4farmbook","_mq4auto_speed","_mq4auto_fishing","_mq4auto_heal"}) do local w=qp[key];if w and w.inst and w.inst:IsValid() and not w._mq4present then w:Hide() end end end
if BP._base.OnDestroy then BP._base.OnDestroy(self) end]==]) then return nil end
-- Translate displayed labels only. Never rename internal button keys.
local labels={
 ['"BUTTON PLACER  ·  DRAG HERE"']='"НАСТРОЙКА КНОПОК"',
 ['"Scanning..."']='"Поиск..."',
 ['"Step: 25 px"']='"Шаг: 25"',
 ['"Step: "']='"Шаг: "',
 ['"Reset", function() self:ResetCurrent()']='"Сброс", function() self:ResetCurrent()',
 ['"Save", function() self:SavePos()']='"Сохранить", function() self:SavePos()',
 ['"Close", function() self:DismissChat()']='"Закрыть", function() self:DismissChat()',
 ['"Rescan", function() self:Rescan()']='"Обновить", function() self:Rescan()',
 ['"Apply all", function()']='"Применить", function()',
 ['"Chat: off"']='"Чат: выкл"',
 ['"Chat: ON"']='"Чат: вкл"',
 ['"Nothing selected."']='"Ничего не выбрано."',
 ['"Could not reset this widget."']='"Не удалось сбросить."',
 ['"No HUD buttons found"']='"Нет кнопок HUD"',
 ['"Run button commands first, then Rescan."']='"Запусти команды, затем обнови."',
 ['"Could not resize this widget."']='"Не удалось изменить размер."',
 ['"Could not move this widget."']='"Не удалось переместить."',
 ['"Widget gone — tap Rescan."']='"Кнопка исчезла. Обнови список."',
 ['"Widget is no longer available. Tap Rescan."']='"Кнопка недоступна. Обнови список."',
 ['"Saving positions + apply snippet..."']='"Сохранение..."',
 ['"Local: %.1f, %.1f%s"']='"Позиция: %.1f, %.1f%s"',
 ['"  [saved]"']='"  [сохранено]"',
 ['"Screen ≈ %s , %s"']='"Экран ≈ %s , %s"',
 ['"Rescan: "']='"Кнопок: "',
 ['"No saved position for "']='"Нет сохранённой позиции: "',
 ['" (size reset)."']='" (размер сброшен)."',
 ['"Positions apply on the next macro run (8.2) or restart."']='"Позиции применятся при запуске макроса."',
 ['"Tap Save again; check mw_macro write perms."']='"Повтори сохранение."',
}
for a,b in pairs(labels) do
 local pos=1
 while true do
  local x,y=body:find(a,pos,true);if not x then break end
  body=body:sub(1,x-1)..b..body:sub(y+1);pos=x+#b
 end
end
-- Only the placer's own colours; keep drag logic, position keys and controls.
local paint={
 {"b:SetTint(.055, .075, .095, alpha or .52)","b:SetTint(.20, .12, .23, alpha or .82)"},
 {"UICOLOURS.GOLD_SELECTED[1], UICOLOURS.GOLD_SELECTED[2], UICOLOURS.GOLD_SELECTED[3], 1",".99, .87, .95, 1"},
 {"self.slHandle:SetTint(1, .82, .18, 1)","self.slHandle:SetTint(.92, .63, .80, 1)"},
}
for _,pair in ipairs(paint) do
 local pos=1
 while true do local x,y=body:find(pair[1],pos,true);if not x then break end;body=body:sub(1,x-1)..pair[2]..body:sub(y+1);pos=x+#pair[2] end
end
return body
end
rawset(_G,"MQ4_PATCH_MOVER",patchMover)
rawset(_G,"MW_L",function(u) if u and u:find("btnplacer.lua",1,true) then return TheSim:GetPersistentString("mq187_mover",function(ok,body) if ok and body then local ran,err=pcall(function() assert(loadstring(body))() end);if not ran then Networking_SystemMessage(tostring(err)) end else Networking_SystemMessage("QoL: редактор не установлен") end end) end;if not u then return TheSim:GetPersistentString("mq4_pack",function(ok,t) if ok and t then assert(loadstring(t))()("menu") end end) end;TheSim:QueryServer(u,function(a,b) if a and b then if u:find("btnplacer.lua",1,true) then local v=patchMover(a);if v then a=v else Networking_SystemMessage("QoL: Button Placer format changed") end end;local f,e=loadstring(a);if f then local ok,err=pcall(f);if not ok then Networking_SystemMessage(tostring(err)) end else Networking_SystemMessage(tostring(e)) end else Networking_SystemMessage("Download failed") end end,"GET") end)
rawset(_G,"MW_TB","https://raw.githubusercontent.com/jarlini69420-bit/Read-only-Public-Clipboard-/main/");local N=Networking_SystemMessage;local R={};local function c(k,v)return string.format([=[TheSim:GetPersistentString("mq4_pack",function(o,s) local a,e=pcall(function() assert(o and s,"Install QoL first");assert(loadstring(s))()(%q,%s) end);if not a then Networking_SystemMessage(tostring(e)) end end)]=],k,tostring(v)) end;for _,row in ipairs({{23,"speed","Оружие и скорость"},{25,"heal","Автолечение"},{1,"boss","Здоровье босса"},{29,"mobhp","Здоровье существ"},{6,"damage","Числа урона"},{7,"buff","Таймеры эффектов"},{3,"light","Автосвет"},{8,"fuel","Заправка фонаря"},{11,"localburn","Таймер света"},{9,"fire","Время горения"},{12,"day","Смена времени суток"},{16,"gather","Автосбор"},{24,"fishing","Авторыбалка"},{17,"till","Вспашка грядок"},{18,"farm","Автоогород"},{19,"crop","Огород: календарь и рост"},{2,"cook","Казан: результат"},{20,"smartpot","Подбор рецептов"},{5,"food","Свойства еды"},{22,"book","Рецепты Варли"},{28,"kitchen","Умная кухня"},{4,"beef","Показатели бифало"},{10,"ride","Таймер езды"},{30,"mountstats","Бифало верхом"},{31,"store","Умный склад"}}) do local i,k,label=row[1],row[2],row[3];R[#R+1]={number="M4-"..i,label=label,parts={{mode="local",text=c(k,true).." --M"},{mode="local",label="Remove now",text=c(k,false)}}} end;rawset(_G,"MQ4_ROWS",R);readMenu(function(b,a) if rawget(_G,"MQ4_MENU_PENDING")~=menustamp then return end;rawset(_G,"MQ4_MENU_PENDING",nil);local okMenu,errMenu=pcall(function() if ThePlayer~=menuplayer or TheFrontEnd:GetActiveScreen()~=menuplayer.HUD or rawget(_G,"MW_BP_SCREEN") then return end;if not a or not b then menuFail("Не удалось прочитать модуль меню");return end;local current=rawget(_G,"MW_CSS_INSTANCE");if current and current.inst and current.inst:IsValid() then return end;local r,n=a:gsub("local function build%(list%)","local function build(list) local rows=rawget(_G,'MQ4_ROWS'); for i=#list,1,-1 do local n=tostring(list[i].number);if n=='17' or n=='9' or n=='9B' then table.remove(list,i) elseif n=='36' or n=='37' or n=='M1' or n=='M8' then for _,part in ipairs(list[i].parts or {}) do if type(part.text)=='string' then local sanitize=rawget(_G,'MQ190_SILENT_EXTERNAL');if sanitize then part.text=sanitize(part.text) end end end end end;for i=#rows,1,-1 do table.insert(list,1,rows[i]) end",1);if n~=1 then menuFail("Несовместимый шаблон меню");return end;
local catalogHook=[==[
 if name=="json" then
  local cache=rawget(_G,"MQ4_MODULE_CACHE")
  if cache and cache.mq191_catalog then cb(cache.mq191_catalog,"R31");return end
  TheSim:GetPersistentString("mq191_catalog_index",function(ok,data)
   local n,len;if ok and type(data)=="string" then n,len=data:match("^(%d+)|(%d+)$");n,len=tonumber(n),tonumber(len) end
   if not n or n<1 or n>100 or not len then cb(nil,"Установи QoL повторно");return end
   local parts={};local function read(i)
    if i>n then local result=table.concat(parts);if #result==len then cb(result,"R31") else cb(nil,"Список команд повреждён") end;return end
    TheSim:GetPersistentString("mq191_catalog_"..i,function(yes,part)
     if not yes or type(part)~="string" then cb(nil,"Список команд не полностью сохранён");return end
     parts[i]=part;read(i+1)
    end)
   end;read(1)
  end)
  return
 end
]==]
local cp1,cp2=r:find("local function getText(url, name, cb)",1,true)
if not cp1 then menuFail("Несовместимый загрузчик списка");return end
r=r:sub(1,cp2).."\n"..catalogHook..r:sub(cp2+1)
local mover=[==[
local patch=rawget(_G,"MQ4_PATCH_MOVER")
if patch then local v=patch(body);if v then body=v else self:Msg("QoL: Button Placer format changed; opening original") end end
]==]
local patched,mn=r:gsub("local chunk, err = loader%(body%)",function() return mover.."\nlocal chunk, err = loader(body)" end,1)
if mn==1 then r=patched else N("QoL: mover hook unavailable") end
-- Keep the existing Settings entry; load the versioned editor from persistent storage.
local ea,eb=r:find('getText(url, "bp", function(body, src)',1,true)
if ea then r=r:sub(1,ea-1)..'local function localMover(_,_,cb) TheSim:GetPersistentString("mq187_mover",function(ok,body) cb(ok and body or nil,"local R20") end) end\n    localMover(url, "bp", function(body, src)'..r:sub(eb+1) else N("QoL: local editor hook unavailable") end
-- Install/Enable applies only these three HUD entries immediately.
local autoDo=[==[
local originalAutoDo=CS.Do
local function qolkey(c)
 local map={["M4-23"]="speed",["M4-25"]="heal",["M4-1"]="boss",["M4-6"]="damage",["M4-7"]="buff",["M4-3"]="light",["M4-8"]="fuel",["M4-11"]="localburn",["M4-9"]="fire",["M4-12"]="day",["M4-16"]="gather",["M4-24"]="fishing",["M4-17"]="till",["M4-18"]="farm",["M4-19"]="crop",["M4-2"]="cook",["M4-20"]="smartpot",["M4-5"]="food",["M4-22"]="book",["M4-28"]="kitchen",["M4-4"]="beef",["M4-10"]="ride",["M4-29"]="mobhp",["M4-30"]="mountstats",["M4-31"]="store"}
 return map[c.num]
end
local function qolLive(c)
 local key=qolkey(c);local live=rawget(_G,"MQ4_IS_ON")
 if key and live then return live(key) end
end
local function qolAvailable(c)
 local available=rawget(_G,"MQ4_AVAILABLE");local key=qolkey(c)
 return not key or not available or available(key)
end
local function qolApply(c,on)
 if on and not qolAvailable(c) then local b=rawget(_G,"MQ192_BRIDGE");if b and b.mode=="guest" and b.ready() then return false,"Функция запрещена хостом." end;if b and b.probe then b.probe() end;return false,"Проверяется приватная связь с сервером. Повтори включение после подключения." end
 local key=qolkey(c);local apply=rawget(_G,"MQ4_APPLY_NOW")
 if not key or not apply then return false,"Переустанови QoL" end
 local ok,e=pcall(apply,key,on)
 if not ok then return false,tostring(e) end
 if qolLive(c)~=on then if on then pcall(apply,key,false) end;return false,"Состояние не подтверждено: "..key end
 return true
end
local function qolToggle(self,c,on)
 local ok,err=qolApply(c,on)
 if not ok then self:Msg("Ошибка: "..err);Networking_SystemMessage("QoL "..tostring(err));self:Refresh();return end
 local saved=status(c)
 if on then
  if saved=="partial" then enablePis(c,c.pis);install(c) elseif saved=="none" then install(c) elseif saved=="off" then enablePis(c,c.pis) end
 else
  if saved=="on" or saved=="partial" then disablePis(c,c.pis) end
 end
 self:Msg(on and "Модуль включён. Закрой меню для игры." or "Модуль остановлен.")
 self:Refresh()
end
function CS:Do(c)
 if not qolkey(c) then return originalAutoDo(self,c) end
 qolToggle(self,c,not qolLive(c))
end
]==]
local rr,an=r:gsub("function CS:DoX%(c, x%)",function() return autoDo.."\nfunction CS:DoX(c, x)" end,1)
if an==1 then r=rr else N("QoL: не удалось подключить управление модулями");return end
local cleanup=[==[
local removed={range=true,armor=true,rarity=true,memory=true,forest=true,abigail=true,autopanel=true}
local function pruneQoL(list)
 local out,changed={},false
 for _,line in ipairs(list) do
  local key=line:match('assert%(loadstring%(s%)%)%(%)%("([%w_]+)",true%)')
  local legacy=rawget(_G,"MQ190_LEGACY_LINE")
   if (legacy and legacy(line)) or (key and removed[key] and line:find('TheSim:GetPersistentString("mq4_pack"',1,true) and line:find("--M",1,true)) then
   changed=true
  else out[#out+1]=line end
 end
 return out,changed
end
local mc,oc
D.macro,mc=pruneQoL(D.macro);D.off,oc=pruneQoL(D.off)
if mc then TheSim:SetPersistentString("mw_macro",table.concat(D.macro,NL),false) end
if oc then TheSim:SetPersistentString("mw_macro_off",table.concat(D.off,NL),false) end
]==]
local pr,pn=r:gsub("D%.macro, D%.off, D%.bak = split%(ok1 and m%), split%(ok2 and o%), false",function(v) return v.."\n"..cleanup end,1)
if pn==1 then r=pr end
-- Only QoL rows receive native item art; the original manager remains intact.
local rowart=[==[
local qoLIcons={
 ["M4-23"]={"cane","RUN"},
 ["M4-25"]={"perogies","HP"},
 ["M4-1"]={"deerclops_eyeball","BOSS"},
 ["M4-6"]={"spear","DMG"},
 ["M4-7"]={"jellybeans","BUFF"},
 ["M4-3"]={"lantern","LIGHT"},
 ["M4-8"]={"lightbulb","FUEL"},
 ["M4-11"]={"minerhat","TIME"},
 ["M4-9"]={"torch","BURN"},
 ["M4-12"]={"pocketwatch_recall","DAY"},
 ["M4-16"]={"backpack","PICK"},
 ["M4-24"]={"fishingrod","FISH"},
 ["M4-17"]={"farm_hoe","TILL"},
 ["M4-18"]={"seeds","FARM"},
 ["M4-19"]={"gardeneerhat","PLAN"},
 ["M4-2"]={"cookpot","POT"},
 ["M4-20"]={"cookbook","RECIPE"},
 ["M4-5"]={"meatballs","FOOD"},
 ["M4-22"]={"portablecookpot_item","WARLY"},
 ["M4-28"]={"meatballs","ЕДА"},
 ["M4-4"]={"beef_bell","BEEF"},
 ["M4-10"]={"saddle_basic","RIDE"},["M4-30"]={"beef_bell","HP"},["M4-31"]={"treasurechest","СКЛАД"},
 ["M4-29"]={"healingsalve","HP"}
}
local qi=qoLIcons[c.num]
if qi then
 local tile=pc(function()
  local bg=r:AddChild(Image("images/hud.xml","equip_slot.tex"))
  rw[#rw+1]=bg
  bg:SetPosition(-558,y);bg:ScaleToSize(48,48);bg:SetClickable(false)
  return bg
 end)
 local holder=r:AddChild(Widget("QoLIcon"));rw[#rw+1]=holder
 holder:SetPosition(-558,y);holder:SetClickable(false)
 local bind=rawget(_G,"MQ4_ICON_BIND")
 local ok=bind and pcall(bind,holder,qi[1],0,0,40,qi[2])
 if not ok then
  local t=holder:AddChild(Text(CHATFONT,15,qi[2]));t:SetClickable(false)
 end
 rw[#rw+1]=mkText(r,-265,y,25,title,530,true,{.96,.92,.82,1},CHATFONT)
else
 rw[#rw+1]=mkText(r,-290,y,25,title,600,true,{.96,.92,.82,1},CHATFONT)
end
]==]
local oldrow='rw[#rw + 1] = mkText(r, -290, y, 25, title, 600, true, { .96, .92, .82, 1 }, CHATFONT)'
local startpos,endpos=r:find(oldrow,1,true)
if startpos then r=r:sub(1,startpos-1)..rowart..r:sub(endpos+1) end
-- Grouped, paginated mobile cards. Keep original macro data, actions and mover.
local ui=[==[
local groups={
 {"Бой",{"M4-23","M4-25","M4-1","M4-6","M4-7","M4-29"}},
 {"Свет",{"M4-3","M4-8","M4-11","M4-9","M4-12"}},
 {"Ресурсы",{"M4-31","M4-16","M4-24"}},
 {"Огород",{"M4-17","M4-18","M4-19"}},
 {"Кухня",{"M4-28","M4-2","M4-20","M4-5","M4-22"}},
 {"Бифало",{"M4-4","M4-10","M4-30"}},
 {"Другие",{}},
  {"Геймпад",{}}
}
local desc={
 ["M4-23"]="Оружие в бою, трость при беге",["M4-25"]="Еда при низком здоровье",["M4-1"]="Точное здоровье • приватно",["M4-6"]="Урон при попадании • приватно",["M4-7"]="Длительность эффектов • приватно",
 ["M4-29"]="Здоровье существ • приватно",["M4-3"]="Свет в темноте",["M4-8"]="Автопополнение топлива",["M4-11"]="Остаток света",["M4-9"]="Точное время • приватно",["M4-12"]="До следующей фазы",
 ["M4-16"]="Предметы и растения",["M4-24"]="Рыбалка в пруду",["M4-17"]="Разметка и вспашка грядок",["M4-18"]="Авто, семена, уход и сбор",["M4-19"]="Все семена и сезонность",
 ["M4-2"]="Будущее блюдо",["M4-20"]="Подходящие ингредиенты",["M4-5"]="Здоровье, сытость, рассудок",["M4-22"]="Книга рецептов Варли",["M4-28"]="1 / 3 / 6 казанов • до 40 готовок",["M4-4"]="Приручение, сытость • приватно",["M4-10"]="Время верхом • приватно",["M4-30"]="Здоровье и седло • приватно",["M4-31"]="Сундуки, холодильники • авторазгрузка"
}
local ext={
 ["0"]="Управление макросами",["1"]="Сортировка экипировки",["2"]="Поворот камеры",["3"]="Быстрая смена предмета",["4"]="Предупреждения об атаках",["5"]="Просмотр свёртков",["6"]="Убрать снег с земли",["7"]="Быстрый перенос предметов",["8"]="Автобег",["9"]="Значок бифало",["10"]="Сезон и лунный цикл",["11"]="Повтор готовки (нужен 8)",["12"]="Очередь действий (нужен 8)",["13"]="Быстрый выбор заклинаний",["14"]="Перевод чата",["15"]="Вспашка (сторонняя)",["16"]="Тревога пожара",["17"]="Здоровье существ",["18"]="Телепорт Виноны",["19"]="Фиксация цели",["20"]="Управление миникартой",["21"]="Привязка бифало (нужен 8)",["22"]="Радиус яркоцвета",["23"]="Смена стороны",["24"]="Группировка предметов",["25"]="Защита своего бифало",["26"]="Расширенный чат",["27"]="Разметка посадки инжира",["28"]="Убрать эффекты безумия",["29"]="Убрать оттенок очков",["30"]="Часы Ванды",["31"]="Отступление Ванды",["32"]="Бесконечный граммофон",["33"]="Быстрый телепорт",["34"]="Не атаковать Абигейл",["35"]="Уведомления дронов WX",["36"]="Отметка корпуса WX",["37"]="Отключить речь мермов",["M1"]="Вернуть мермов домой",["M2"]="Защита WINbot",["M4"]="Открытие консоли",["M5"]="Скрыть интерфейс",["M6"]="Отдалить камеру",["M7"]="Температура персонажа",["M8"]="Сохранить мир",["M9"]="Макросы в браузере",["M10"]="Очистить историю консоли",["T1"]="Тест: бессмертие и крафт",["T2"]="Тест бифало",["T3"]="Удаление глазоцвета",["T4"]="Смена персонажа",["T5"]="Отладка браузера"
}
local extras={
 ["Optional macro runner after setup"]="Дополнительный запуск макроса",
 ["Optional Peek without razor"]="Просмотр без бритвы",
 ["Optional Enable spell selection by swiping the virtual D-pad"]="Выбор заклинаний жестом",
 ["Alternative HP data sender for high-HP mobs only"]="Только существа с большим HP",
 ["Alternative Circular Map option"]="Круглая миникарта",
 ["Optional minimap fade and remove button backgrounds"]="Прозрачная миникарта",
 ["Optional minimap opacity styling"]="Настройка прозрачности",
 ["Optional Run the upload/open-browser step"]="Открыть в браузере",
 ["Remove the closest eyeplant"]="Убрать ближайший глазоцвет",
 ["Optional Spawn 67 Moon Rock Idols"]="Создать лунные идолы",
 ["Remove nearby idols"]="Убрать ближайшие идолы"
}
local icons={["M4-23"]="cane",["M4-25"]="perogies",["M4-1"]="deerclops_eyeball",["M4-29"]="healingsalve",["M4-6"]="spear",["M4-7"]="jellybeans",["17"]="healingsalve",["M4-3"]="lantern",["M4-8"]="lightbulb",["M4-11"]="minerhat",["M4-9"]="torch",["M4-12"]="pocketwatch_recall",["M4-16"]="backpack",["M4-24"]="fishingrod",["M4-17"]="farm_hoe",["M4-18"]="seeds",["M4-19"]="gardeneerhat",["M4-2"]="cookpot",["M4-20"]="cookbook",["M4-5"]="meatballs",["M4-22"]="portablecookpot_item",["M4-28"]="meatballs",["M4-4"]="beef_bell",["M4-10"]="saddle_basic",["M4-30"]="beef_bell",["M4-31"]="treasurechest"}
local function txt(parent,x,y,n,str,col)
 local t=parent:AddChild(Text(CHATFONT or UIFONT,n,str));t:SetPosition(x,y,0);t:SetClickable(false);t:SetColour(unpack(col or {.94,.94,.87,1}));return t
end
local function fit(t,str,width,height,size,minsize)
 str=tostring(str or "");if t.ResetRegionSize then t:ResetRegionSize() end
 if t.SetSize then t:SetSize(size) end;t:SetString(str)
 if t.GetRegionSize and t.SetSize then
  local w=t:GetRegionSize()
  while type(w)=="number" and w>width and size>minsize do size=math.max(minsize,size-1);t:SetSize(size);w=t:GetRegionSize() end
  if type(w)=="number" and w>width then
   local short=str
   for _=1,160 do
    if #short==0 then t:SetString("");break end
    short=short:gsub("[^\128-\191][\128-\191]*$","");t:SetString(short.."…")
    local a=t:GetRegionSize();if type(a)~="number" or a<=width then break end
   end
  end
 end
 if t.SetRegionSize then t:SetRegionSize(width,height);t:SetHAlign(ANCHOR_MIDDLE) end
end
local function fitroot(self)
 local r=self.root;if not r or not r.inst or not r.inst:IsValid() then return end
 local sw,sh=TheSim:GetScreenSize();if type(sw)~="number" or type(sh)~="number" or sw<=0 or sh<=0 then return end
 if sw==self.fitw and sh==self.fith then return end
 r:SetScale(1,1,1)
 if r.GetWorldScale then local sc=r:GetWorldScale();if sc and sc.x and sc.y and sc.x>0 and sc.y>0 then
  local m=math.min(1,sw*.97/(1236*sc.x),sh*.96/(696*sc.y))
  if m>0 then r:SetScale(m,m,m);self.fitw,self.fith=sw,sh end
 end else self.fitw,self.fith=sw,sh end
end
local function rect(parent,x,y,w,h,col)
 local im=mkBox(parent,x,y,w,h,col[1],col[2],col[3],col[4] or 1);im:SetClickable(false);return im
end
local function btn(parent,x,y,w,h,label,fn,col)
 local b=parent:AddChild(ImageButton("images/global.xml","square.tex","square.tex","square.tex"));b:SetPosition(x,y,0)
 -- Preserve the rectangle when ImageButton swaps its square texture on press/focus.
 b.scale_on_focus=false;b.move_on_click=false
 if b.ForceImageSize then b:ForceImageSize(w,h) else b.size_x=w;b.size_y=h;b.image:ScaleToSize(w,h) end
 if b.SetFocusScale then b:SetFocusScale(1,1,1) end
 if b.ForceImageSize then b:ForceImageSize(w,h) else b.image:ScaleToSize(w,h) end
 b.image:SetTint(unpack(col or {.19,.27,.28,1}))
 rect(b,0,-h/2+1,w-4,2,{.44,.55,.49,.8})
 local t=txt(b,0,0,29,label);fit(t,label,w-8,h-8,29,20);b:SetOnClick(function() local PP=rawget(_G,"MQ_PAD");if PP and PP.learnTap then pcall(PP.learnTap) end;local ok,e=pcall(fn);if not ok then Networking_SystemMessage('QoL меню: '..tostring(e)) end end);return b,t
end
local function own(c) return c.num:match("^M4%-%d+$")~=nil end
local PADMODE={press="Нажатие",click="Клик",hold="Зажатие"}
local PADNEXT={click="press",press="hold",hold="click"}
local PADCOL={idle={.20,.28,.30,1},on={.36,.84,.54,1},sel={.85,.65,.20,1},bound={.24,.42,.37,1}}
local PADG={
 {"LT","LT",310,-15,200,55,false},{"RT","RT",770,-15,200,55,false},
 {"LB","LB",310,80,220,78,false},{"RB","RB",770,80,220,78,false},
 {"LS","LS",318,352,172,172,true},{"RS","RS",657,541,172,172,true},
 {"SELECT","Sel",472,268,96,46,false},{"START","Menu",609,268,96,46,false},
 {"Y","Y",792,271,82,82,true},{"X","X",708,355,82,82,true},{"B","B",876,355,82,82,true},{"A","A",792,439,82,82,true},
 {"DPAD_UP","^",407,497,58,58,false},{"DPAD_DOWN","v",407,609,58,58,false},
 {"DPAD_LEFT","<",351,553,58,58,false},{"DPAD_RIGHT",">",463,553,58,58,false},
}
local function padName(c) return own(c) and c.label or ext[c.num] or c.label end
local function padCardButton(self,card,c)
 local P=rawget(_G,"MQ_PAD");if not P then return end
 local b=P.get(c.num)
 btn(card,205,64,64,44,"Пад",function() self:PadAssign(c) end,b and {.30,.50,.36,1} or {.20,.27,.28,1})
end
local function padCircle(parent,x,y,d,col)
 local bars={};local R=d/2;local n=math.max(5,math.floor(d/7));local h=d/n
 for i=1,n do
  local yy=-R+(i-.5)*h;local w=2*math.sqrt(math.max(0,R*R-yy*yy))
  bars[#bars+1]=rect(parent,x,y+yy,w+1,h+.6,col)
 end
 return bars
end
local function padHit(parent,x,y,w,h,fn)
 local b=parent:AddChild(ImageButton("images/global.xml","square.tex","square.tex","square.tex"));b:SetPosition(x,y,0)
 b.scale_on_focus=false;b.move_on_click=false
 if b.ForceImageSize then b:ForceImageSize(w,h) else b.size_x=w;b.size_y=h;b.image:ScaleToSize(w,h) end
 if b.SetFocusScale then b:SetFocusScale(1,1,1) end
 if b.ForceImageSize then b:ForceImageSize(w,h) else b.image:ScaleToSize(w,h) end
 b.image:SetTint(0,0,0,0)
 b:SetOnClick(function()
  local PP=rawget(_G,"MQ_PAD");if PP and PP.learnTap then pcall(PP.learnTap) end
  local ok,e=pcall(fn);if not ok then Networking_SystemMessage('Пульт: '..tostring(e)) end
 end)
 return b
end
local function removeNow(c)
 if own(c) then return qolApply(c,false) end
 for i,p in ipairs(c.parts or {}) do if kindOf(p)=="remove" then execPart(p,i) end end
 return true
end
local originalRun=CS.Run
function CS:RunRunner()
 local owner=ThePlayer;local apply=rawget(_G,"MQ4_APPLY_NOW");local available=rawget(_G,"MQ4_AVAILABLE");local live=rawget(_G,"MQ4_IS_ON")
 if not owner or not apply then self:Msg("Установи QoL повторно.");return end
 local n,sk,err=0,0,0;local done={}
 for _,line in ipairs(D.macro or {}) do
  local k=line:match('assert%(loadstring%(s%)%)%(%)%("([%w_]+)",true%)')
  if k and line:find('mq4_pack',1,true) then
   local known=rawget(_G,"MQ195_KNOWN");if done[k] or (known and not known(k)) or (available and not available(k)) then sk=sk+1
   else
    done[k]=true;local ok,e=true,nil;if not live or not live(k) then ok,e=pcall(apply,k,true) end
    if ok then n=n+1 else err=err+1;Networking_SystemMessage("QoL "..k..": "..tostring(e)) end
   end
  else
   local legacy=rawget(_G,"MQ190_LEGACY_LINE")
   local code=line:sub(2);local tag=code:match("^@([%w_,]+)|");if tag then code=code:sub(#tag+3) end
   if (legacy and legacy(line)) or (tag and not (","..tag..","):find(","..owner.prefab..",",1,true)) or (line:sub(1,1)=="R" and not TheWorld.ismastersim) or line:find('c_announce',1,true) or line:find('TheNet:Announce',1,true) or line:find('TheNet:SystemMessage',1,true) then sk=sk+1
   else
    local ok,e=pcall(function()
     if line:sub(1,1)=="R" then local x,_,z=owner.Transform:GetWorldPosition();TheNet:SendRemoteExecute(code,x,z) elseif line:sub(1,1)=="L" then ExecuteConsoleCommand(code) else error("Неизвестный формат макроса") end
    end)
    if ok then n=n+1 else err=err+1;Networking_SystemMessage("Макрос: "..tostring(e)) end
   end
  end
 end
 self:Msg("Макросы: "..n.." применено, "..sk.." пропущено, "..err.." ошибок.");self:Refresh()
end
function CS:Run(c,t)
 if not own(c) then return originalRun(self,c,t) end
 if qolLive(c) and status(c)=="on" then self:Msg("Уже включено.");return end
 qolToggle(self,c,true)
end
local function screenalive(self)
 return self and self.inst and self.inst:IsValid()
end
function CS:Msg(m)
 if not screenalive(self) or not self.msg then return end
 m=tostring(m or "")
 if m:find("Added ",1,true) or m:find("Enabled ",1,true) then m="Сохранено. Нажми «Запуск» для применения."
 elseif m:find("Disabled ",1,true) then m="Отключено в макросе."
 elseif m:find("Ran ",1,true) then m="Команда запущена."
 elseif m:find("Deleted ",1,true) then m="Удалено из макроса."
 elseif m:find("Loading button placer",1,true) then m="Загрузка настройки кнопок..."
 elseif m:find("Button placer",1,true) then m="Ошибка настройки кнопок: "..m
 elseif m:find("Reloading command list",1,true) then m="Обновляю список..."
 elseif m:find("Command list reloaded",1,true) then m="Список обновлён."
 elseif m:find("Reload failed",1,true) then m="Не удалось обновить список: "..m
 elseif m:find("Now using:",1,true) then m="Выбран другой вариант."
 elseif m:find("Back to the first option",1,true) then m="Выбран исходный вариант."
 elseif m:find("Offline",1,true) or m:find("Network is tried",1,true) then m="Настройки сохранены."
 end
 fit(self.msg,m,995,36,25,18)
end
function CS:List()
 local map={};for _,c in ipairs(D.clips or {}) do map[c.num]=c end
 local out={}
 local function put(c,sub)
  if not c then return end
  local s,ch,a,b=status(c)
  local saved=s
  if own(c) then
   if qolLive(c)==true then s="on"
   elseif not qolAvailable(c) then s="unavailable"
   elseif saved=="on" or saved=="partial" then s="saved"
   elseif saved~="none" then s="off" end
  end
  out[#out+1]={c=c,s=s,saved=saved,ch=ch,a=a,b=b}
  if sub then for _,x in ipairs(c.extras or {}) do out[#out+1]={c=c,x=x,s=s} end end
 end
 local gi=self.group or 1
 if gi==8 then
 elseif gi<7 then
  for _,id in ipairs(groups[gi][2]) do put(map[id],not (own(map[id] or {num=""}))) end
 else
  for _,c in ipairs(D.clips or {}) do if not own(c) and c.num~="17" and c.num~="0" and not HIDDEN[c.num] then put(c,true) end end
 end
 return out
end
function CS:Scroll(n)
 local count=#self:List()
 local page=math.floor((self.top-1)/4)+1;page=math.max(1,math.min(math.max(1,math.ceil(count/4)),page+(n<0 and -1 or 1)));self.top=(page-1)*4+1
 self:Refresh()
end
function CS:Refresh0()
 if not screenalive(self) then return end
 for _,w in ipairs(self.rw or {}) do if w and w.inst and w.inst:IsValid() then w:Kill() end end;self.rw={}
 local list=self:List();local page=math.max(1,math.floor(((self.top or 1)-1)/4)+1)
 local pages=math.max(1,math.ceil(#list/4));page=math.min(page,pages);self.top=(page-1)*4+1
 self.pgt:SetString(page.." / "..pages)
 local b=rawget(_G,"MQ192_BRIDGE");local st=b and b.state
 local states={["local"]="Локально",ready=(b and b.mode=="guest") and "Гость QoL" or "Связь есть",checking="Проверка связи",failed="Нет ответа",unsupported="Нет RPC",idle="Не проверено",denied="Доступ закрыт"}
 fit(self.subtitle,groups[self.group][1].."  •  "..#list.."  |  "..(states[st] or "Нет связи"),650,40,29,22)
 for i,b in ipairs(self.tabs) do b.image:SetTint(unpack(i==self.group and {.29,.42,.33,1} or {.16,.23,.24,1})) end
 local statusname={on="Подключено",off="Остановлено",none="Не установлено",partial="Частично",tool="Инструмент",saved="Сохранено, не запущено",unavailable="Нет приватной связи"}
 for j=1,4 do
  local item=list[self.top+j-1]
  if item then
   local c,x=item.c,item.x;local s=item.s
   local card=self.root:AddChild(Widget("QoLCard"));self.rw[#self.rw+1]=card
   local col=(j-1)%2;local row=math.floor((j-1)/2);card:SetPosition(-153+col*497,122-row*213,0)
   rect(card,0,-3,478,206,{.03,.05,.055,.65});rect(card,0,0,478,202,{.27,.36,.34,1});rect(card,0,0,475,199,{.135,.19,.20,1});rect(card,-237,0,4,198,s=="on" and {.69,.87,.72,1} or {.43,.53,.49,1});rect(card,0,-35,448,1,{.27,.36,.34,1})
   local name=x and (extras[x.p.label] or "Дополнительная часть "..x.k) or (own(c) and c.label or ext[c.num] or c.label)
   local ic=icons[c.num];if ic and not x then
    rect(card,-194,48,72,72,{.08,.12,.13,1})
    local bind=rawget(_G,"MQ4_ICON_BIND");if bind then pcall(bind,card,ic,-194,48,58) end
   end
   local tx=ic and not x and 39 or 0
   local title=txt(card,tx,62,31,name);fit(title,name,ic and not x and 290 or 380,40,31,20)
   local details=x and ((x.kind=="alternative" and "Альтернатива") or (x.kind=="optional" and "Дополнительно") or "Удаление") or (desc[c.num] or (c.needsHost and "Требуются права хоста" or "Сторонняя команда"))
   local d=txt(card,tx,23,26,details,{.93,.86,.90,1});fit(d,details,ic and not x and 360 or 450,35,26,20)
    if not x then padCardButton(self,card,c) end
   local sy=-66
   if x then
    if x.pi then
     local selected=D.pm[x.pi]~=nil
     btn(card,-108,sy,192,54,selected and "Выключить" or "Выбрать",function() self:DoX(c,x) end)
    end
    btn(card,108,sy,192,54,"Запуск",function() self:RunX(c,x) end,{.25,.34,.33,1})
   else
    local lab=statusname[s] or "—"
    local bridge=rawget(_G,"MQ192_BRIDGE")
    if s=="unavailable" and bridge then
     if bridge.state=="checking" then lab="Проверяется связь..."
     elseif bridge.state=="unsupported" then lab="RPC не поддерживается"
     elseif bridge.state=="failed" then lab="Нет ответа сервера"
     elseif bridge.state=="denied" or (bridge.mode=="guest" and bridge.ready()) then lab="Запрещено хостом" end
    end
    if own(c) and s=="on" then local state=rawget(_G,"MQ4_ACTIVITY");local activity=state and state(qolkey(c));if activity then lab=activity end
    elseif not own(c) and s=="on" then lab="Сохранено в макросе" end
    local st=txt(card,0,-15,26,lab,s=="on" and {.75,.97,.79,1} or {.93,.85,.89,1});fit(st,lab,430,34,26,20)
    if own(c) then
     local hasSaved=item.saved~="none";local unavailable=s=="unavailable";local pending=rawget(_G,"MQ196_PENDING");local waiting=pending and pending(qolkey(c))
     if not unavailable then
      btn(card,(hasSaved or s=="on") and -110 or 0,sy,200,54,s=="on" and "Выключить" or "Включить",function() self:Do(c) end,s=="on" and {.24,.33,.32,1} or {.30,.43,.35,1})
     else
      btn(card,(hasSaved or waiting) and -110 or 0,sy,200,54,"Проверить связь",function() local b=rawget(_G,"MQ192_BRIDGE");if b and b.probe then b.probe();self:Msg("Проверяю адресную связь с сервером.") else self:Msg("Установи QoL повторно.") end end)
     end
     if waiting and not hasSaved then
      btn(card,110,sy,200,54,"Отменить",function() local ok,err=qolApply(c,false);if not ok then self:Msg("Ошибка: "..tostring(err)) else self:Msg("Автозапуск отменён.") end;self:Refresh() end)
     elseif hasSaved or s=="on" then
      btn(card,110,sy,200,54,"Удалить",function()
       if self.darmed~=c or GetTime()>(self.deleteUntil or 0) then self.darmed=c;self.deleteUntil=GetTime()+4;self:Msg("Подтверди удаление повторным нажатием.");return end
       self.darmed=nil;local ok,err=removeNow(c);if not ok then self:Msg("Ошибка: "..tostring(err));return end;deletePis(c,c.pis);self:Msg("Модуль остановлен и удалён.");self:Refresh()
      end,{.41,.22,.30,1})
     end
    else
     if s~="tool" then btn(card,-151,sy,138,54,s=="on" and "Выкл." or "Вкл.",function() self:Do(c) end,s=="on" and {.24,.33,.32,1} or {.30,.43,.35,1}) end
     btn(card,0,sy,138,54,"Запуск",function() if s=="tool" and self.armed~=c then self:Msg("Нажми «Запуск» ещё раз.") end;self:Run(c,nil) end,{.25,.34,.33,1})
     if s~="tool" and s~="none" then btn(card,151,sy,138,54,"Удалить",function() self:Del(c,nil,nil) end,{.41,.22,.30,1}) end
    end
   end
  end
 end
end
function CS:ShowMode()
 if self.modeText then self.modeText:SetString(self.localFirst and "Офлайн" or "Онлайн") end
end
-- No global touch listeners in this layout: paging and taps never fight each other.
function CS:PadAssign(c)
 local P=rawget(_G,"MQ_PAD");if not P then self:Msg("Пульт не загружен. Установи QoL повторно.");return end
 local num=c.num;local name=padName(c);local old=P.get(num)
 self:Msg("Нажми кнопку или комбинацию на геймпаде: зажми вместе, потом отпусти")
 P.cancel()
 P.captureBind(function(keys,ok)
  if not screenalive(self) then return end
  self.inst:DoTaskInTime(0,function()
   if not screenalive(self) then return end
   if ok and keys and #keys>0 then
    P.set(num,{keys=keys,mode=(old and old.mode) or "click",plus=old and old.plus or false,name=name,key=qolkey(c)})
    self:Msg("«"..name.."»: "..P.bindtext(P.get(num)).." • "..(PADMODE[P.get(num).mode] or ""))
   else self:Msg("Назначение отменено") end
   self:Refresh()
  end)
 end)
end
function CS:PadRebind(num)
 local P=rawget(_G,"MQ_PAD");if not P then return end
 local old=P.get(num);if not old then return end
 self:Msg("Нажми новую кнопку или комбинацию на геймпаде")
 P.cancel()
 P.captureBind(function(keys,ok)
  if not screenalive(self) then return end
  self.inst:DoTaskInTime(0,function()
   if not screenalive(self) then return end
   if ok and keys and #keys>0 then
    P.set(num,{keys=keys,mode=old.mode,plus=old.plus,name=old.name,key=old.key})
    self:Msg("Назначено: "..P.bindtext(P.get(num)))
   else self:Msg("Назначение отменено") end
   self:Refresh()
  end)
 end)
end
function CS:PadTap(id)
 local P=rawget(_G,"MQ_PAD");if not P then return end
 local pd=self.pad
 if pd.cal then
  P.cancel();pd.calsel=id
  self:Msg("Нажми на геймпаде кнопку «"..id.."»")
  P.captureCal(function(codes,ok)
   if not screenalive(self) then return end
   self.inst:DoTaskInTime(0,function()
    if not screenalive(self) then return end
    pd.calsel=nil
    if ok and codes and #codes>0 then P.setMap(id,codes);self:Msg(id..": кнопка запомнена") else self:Msg("Калибровка отменена") end
    self:Refresh()
   end)
  end)
  self:Refresh()
 else
  pd.sel=(pd.sel~=id) and id or nil;pd.page=1
  self:Refresh()
 end
end
function CS:PadTick()
 if not screenalive(self) or self.group~=8 or not self.pad or not self.pad.bars then return end
 local P=rawget(_G,"MQ_PAD");if not P then return end
 local pd=self.pad
 for id,parts in pairs(pd.bars) do
  local st=0
  if pd.sel==id or pd.calsel==id then st=2 elseif P.pressed(id) then st=1 elseif pd.bound[id] then st=3 end
  if pd.last[id]~=st then
   pd.last[id]=st
   local c=PADCOL.idle;if st==2 then c=PADCOL.sel elseif st==1 then c=PADCOL.on elseif st==3 then c=PADCOL.bound end
   for _,im in ipairs(parts) do if im and im.inst and im.inst:IsValid() then im:SetTint(c[1],c[2],c[3],c[4]) end end
  end
 end
 if pd.stat and pd.stat.inst and pd.stat.inst:IsValid() and pd.logver~=P.logver then
  pd.logver=P.logver
  local e=P.log[1]
  local s=e and ("Нажато: "..(e.b or "?").."  •  "..e.s.."  ("..(e.d and "нажата" or "отпущена")..")") or "Нажми любую кнопку на геймпаде"
  fit(pd.stat,s,430,30,22,15)
 end
end
function CS:PadDraw()
 if not screenalive(self) then return end
 local P=rawget(_G,"MQ_PAD")
 if not P then self:Msg("Пульт не загружен. Установи QoL повторно.");return end
 local r=self.root
 self.pad=self.pad or {page=1,cal=false}
 local pd=self.pad
 local ctl=r:AddChild(Widget("PadCtl"));self.rw[#self.rw+1]=ctl
 local panel=r:AddChild(Widget("PadPanel"));self.rw[#self.rw+1]=panel
 fit(self.subtitle,"Геймпад  •  назначено "..P.count().."  |  "..(pd.cal and "калибровка кнопок" or "обычный режим"),650,40,29,22)
 local sc,ox,oy=.58,-185,12
 local function X(px) return ox+(px-540)*sc end
 local function Y(py) return oy-(py-300)*sc end
 local bound={}
 for _,it in ipairs(P.assigned()) do for _,k in ipairs(it.b.keys) do bound[k]=true end end
 pd.bars={};pd.bound=bound;pd.last={};pd.logver=nil
 for _,g in ipairs(PADG) do
  local id,lb=g[1],g[2];local px,py,pw,ph=X(g[3]),Y(g[4]),g[5]*sc,g[6]*sc
  local parts
  if g[7] then parts=padCircle(ctl,px,py,pw,PADCOL.idle) else parts={rect(ctl,px,py,pw,ph,PADCOL.idle)} end
  pd.bars[id]=parts
  local t=txt(ctl,px,py,28,lb);fit(t,lb,pw-6,ph,math.max(16,math.min(30,math.floor(ph*.5))),12)
  padHit(ctl,px,py,pw,ph,function() self:PadTap(id) end)
 end
 pd.stat=txt(ctl,-185,-212,22,"",{.78,.86,.80,1})
 local PX,PW=70,530;local cx=PX+PW/2
 rect(panel,cx,3,PW,470,{.115,.16,.17,1});rect(panel,cx,236,PW,3,{.69,.78,.62,1})
 local head=pd.sel and ("Кнопка: "..(P.NAME[pd.sel] or pd.sel)) or "Все назначения"
 local th=txt(panel,cx,212,28,head,{.95,.90,.62,1});fit(th,head,PW-30,36,28,20)
 local items={}
 for _,it in ipairs(P.assigned()) do
  local ok=not pd.sel
  if pd.sel then for _,k in ipairs(it.b.keys) do if k==pd.sel then ok=true end end end
  if ok then items[#items+1]=it end
 end
 local per=4;local pages=math.max(1,math.ceil(#items/per));pd.page=math.max(1,math.min(pd.page or 1,pages))
 if #items==0 then
  local m1=pd.sel and "На эту кнопку ничего не назначено" or "Пока ничего не назначено"
  local a=txt(panel,cx,120,25,m1,{.86,.91,.85,1});fit(a,m1,PW-30,34,25,18)
  local m2="Назначай функции на других вкладках: кнопка «Пад» на карточке"
  local b2=txt(panel,cx,78,21,m2,{.70,.78,.74,1});fit(b2,m2,PW-30,30,21,15)
 end
 for i=1,per do
  local it=items[(pd.page-1)*per+i]
  if it then
   local y0=160-(i-1)*98;local b=it.b;local num=it.num
   rect(panel,cx,y0,PW-24,92,{.135,.19,.20,1})
   local nm=b.name or num;local n1=txt(panel,cx,y0+30,26,nm);fit(n1,nm,PW-50,34,26,17)
   local bt=P.bindtext(b);local n2=txt(panel,cx,y0+2,22,bt,{.80,.95,.85,1});fit(n2,bt,PW-50,30,22,15)
   local function upd(f)
    local nb={keys=b.keys,mode=b.mode,plus=b.plus,name=b.name,key=b.key};f(nb);P.set(num,nb);self:Refresh()
   end
   btn(panel,cx-183,y0-30,112,38,PADMODE[b.mode or "click"] or "?",function() upd(function(nb) nb.mode=PADNEXT[nb.mode or "click"] or "click" end) end)
   btn(panel,cx-81,y0-30,76,38,"+люб.",function() upd(function(nb) nb.plus=not nb.plus end) end,b.plus and {.30,.50,.36,1} or nil)
   btn(panel,cx+13,y0-30,96,38,"Кнопки",function() self:PadRebind(num) end)
   btn(panel,cx+112,y0-30,86,38,"Снять",function() P.clear(num);self:Refresh() end,{.41,.22,.30,1})
   btn(panel,cx+201,y0-30,76,38,"Тест",function() P.trigger(num) end,{.25,.34,.33,1})
  end
 end
 btn(panel,cx-215,-208,56,40,"‹",function() pd.page=math.max(1,pd.page-1);self:Refresh() end)
 btn(panel,cx-95,-208,170,40,pd.cal and "Калибровка ВКЛ" or "Калибровка",function()
  pd.cal=not pd.cal;pd.calsel=nil;P.cancel()
  self:Msg(pd.cal and "Калибровка: тапни кнопку на схеме и нажми её на геймпаде" or "Обычный режим")
  self:Refresh()
 end,pd.cal and {.50,.40,.14,1} or nil)
 btn(panel,cx+48,-208,96,40,"Сбросить",function() P.resetMap();self:Msg("Калибровка сброшена");self:Refresh() end,{.41,.22,.30,1})
 txt(panel,cx+140,-208,24,pd.page.." / "..pages)
 btn(panel,cx+205,-208,56,40,"›",function() pd.page=math.min(pages,pd.page+1);self:Refresh() end)
 if not self.padtask then
  self.padtask=self.inst:DoPeriodicTask(.1,function()
   local ok,e=pcall(function() self:PadTick() end)
   if not ok and not self.padterr then self.padterr=true Networking_SystemMessage("Пульт: "..tostring(e)) end
  end)
 end
 self:PadTick()
end
function CS:Refresh()
 self:Refresh0()
 if self.group==8 then
  local ok,e=pcall(function() self:PadDraw() end)
  if not ok then Networking_SystemMessage("Пульт (вкладка): "..tostring(e)) end
 end
end
local padOldOC=CS.OnControl
function CS:OnControl(c,d)
 local P=rawget(_G,"MQ_PAD")
 if P then
  pcall(P.feed,c,d)
  if P.capturing() and P.mapped(c) then return true end
  if self.group==8 and c==CONTROL_CANCEL then return true end
 end
 return padOldOC(self,c,d)
end
local padDummy=setmetatable({group=1,top=1,rw={},fi=1},{__index=CS})
rawset(_G,"MQ_PAD_RUNNER",function(num)
 local c
 for _,x in ipairs(D.clips or {}) do if x.num==num then c=x;break end end
 if not c then return false,"функция «"..tostring(num).."» не найдена (открой меню один раз)" end
 local s=rawget(_G,"MW_CSS_INSTANCE")
 if not (s and s.inst and s.inst:IsValid() and TheFrontEnd:GetActiveScreen()==s) then s=padDummy end
 if qolkey(c) then qolToggle(s,c,not qolLive(c)) else s:Run(c,nil) end
 return true
end)
]==]
local constructor=[==[
local CS = Class(Screen, function(self)
 Screen._ctor(self,"MWTestCmdScreen")
 self.fi,self.top,self.rw,self.group=1,1,{},math.max(1,math.min(8,tonumber(rawget(_G,"MQ4_LAST_GROUP")) or 1))
 rawset(_G,"MW_CSS_INSTANCE",self)
 local shade=self:AddChild(Image("images/global.xml","square.tex"));shade:SetVAnchor(ANCHOR_MIDDLE);shade:SetHAnchor(ANCHOR_MIDDLE);shade:ScaleToSize(4500,2600);shade:SetTint(.025,.045,.05,.80);shade:SetClickable(false)
 local r=self:AddChild(Widget("root"));self.root=r
 r:SetVAnchor(ANCHOR_MIDDLE);r:SetHAnchor(ANCHOR_MIDDLE);r:SetScaleMode(SCALEMODE_PROPORTIONAL)
 self:BuildQoL()
end)

]==]
local build=[==[
function CS:BuildQoL()
 local r=self.root;fitroot(self)
 self.inst:DoPeriodicTask(.5,function()
  if not screenalive(self) or TheFrontEnd:GetActiveScreen()~=self then return end
  fitroot(self)
 end)
 rect(r,0,-3,1236,696,{.035,.05,.055,.92});rect(r,0,0,1230,690,{.27,.36,.33,1});rect(r,0,0,1226,686,{.075,.105,.115,1})
 rect(r,0,340,1222,4,{.69,.78,.62,1})
 rect(r,-507,-4,194,482,{.115,.16,.17,1})
 txt(r,-462,301,36,"Пульт",{.95,.95,.87,1})
 txt(r,-308,301,23,"R49 • 2.0.2",{.69,.78,.62,1})
 self.subtitle=txt(r,-5,265,29,"")
 local function profileName()
  local f=rawget(_G,"MQ47_HUD_STATUS");local n=f and f();return n or "Smart"
 end
 local function options(title,subtitle,rows)
  local modal=Screen("QoLOptions");local root=modal:AddChild(Widget("root"))
  root:SetHAnchor(ANCHOR_MIDDLE);root:SetVAnchor(ANCHOR_MIDDLE);root:SetScaleMode(SCALEMODE_PROPORTIONAL)
  local sw,sh=TheSim:GetScreenSize();local ws=root.GetWorldScale and root:GetWorldScale()
  if ws and ws.x>0 and ws.y>0 then local m=math.min(1,sw*.92/(640*ws.x),sh*.92/(480*ws.y));root:SetScale(m,m,m) end
  rect(root,0,0,636,474,{.065,.095,.105,1});rect(root,0,233,632,3,{.69,.78,.62,1})
  local head=txt(root,0,194,30,title);fit(head,title,600,42,30,22)
  local detail=txt(root,0,151,23,subtitle);fit(detail,subtitle,600,32,23,19)
  local function close() if TheFrontEnd:GetActiveScreen()==modal then TheFrontEnd:PopScreen(modal) end end
  for i,row in ipairs(rows) do local label,fn=row[1],row[2]
   btn(root,0,104-(i-1)*60,580,52,label,function() close();if screenalive(self) then fn() end end)
  end
  btn(root,0,-193,220,48,"Назад",close,{.20,.27,.28,1})
  local old=modal.OnControl
  modal.OnControl=function(screen,c,down) if old and old(screen,c,down) then return true end;if c==CONTROL_CANCEL and not down then close();return true end end
  TheFrontEnd:PushScreen(modal)
 end
 local _,profileText=btn(r,-88,301,172,52,"Вид: "..profileName(),function()
  local rows={}
  for _,v in ipairs({{"minimal","Minimal • меньше панелей"},{"smart","Smart • адаптация к бою"},{"advanced","Advanced • штатный HUD"},{"custom","Custom • свой набор"}}) do
   local key,name=v[1],v[2]
   rows[#rows+1]={name,function()
    local f=rawget(_G,"MQ47_PROFILE");local ok,msg;if f then ok,msg=f(key) end
    fit(self.profileText,"Вид: "..profileName(),164,44,26,18);self:Msg(msg or "Профили недоступны")
   end}
  end
  options("Профиль HUD","Видимость, не отключение функций",rows)
 end,{.22,.32,.33,1})
 self.profileText=profileText
 self.inst:DoPeriodicTask(.8,function()
  if not screenalive(self) or TheFrontEnd:GetActiveScreen()~=self then return end
  local name=profileName();if self.profileName~=name then self.profileName=name;fit(self.profileText,"Вид: "..name,164,44,26,18) end
 end)
 btn(r,91,301,158,52,"Быстрые",function()
  local function edit(key)
   rawset(_G,"MQ202_EDIT_TARGET",key);self:OpenMover()
  end
  local f=rawget(_G,"MQ47_COMBAT");local combat=f and f()
  options("Быстрые настройки","Редактор выбранной панели или режим боя",{
   {"Склад",function() edit("_mq4store") end},
   {"Кухня",function() edit("_mq4kitchen") end},
   {"Огород",function() edit("_mq4farmfarm") end},
   {combat and "Бой: авто-скрытие ВКЛ" or "Бой: авто-скрытие ВЫКЛ",function() if f then local ok,msg=f(not combat);self:Msg(ok and "Режим боя изменён" or (msg or "Недоступно")) end end}
  })
 end,{.22,.32,.33,1})
 local function pausestate() return ThePlayer and ThePlayer._mqpause==true end
 local _,pt=btn(r,260,301,204,52,pausestate() and "Продолжить" or "Пауза",function()
  if not ThePlayer then return end
  ThePlayer._mqpause=not ThePlayer._mqpause
  fit(self.pausetext,pausestate() and "Продолжить" or "Пауза",196,44,27,19);self:Refresh()
  self:Msg(pausestate() and "Автоматизация приостановлена; HUD остаётся." or "Автоматизация возобновлена.")
 end,{.28,.38,.31,1})
 self.pausetext=pt
 btn(r,527,301,146,52,"Закрыть",function() if TheFrontEnd:GetActiveScreen()==self then TheFrontEnd:PopScreen() end end,{.20,.27,.28,1})
 self.tabs={}
 local tabart={"spear","lantern","backpack","seeds","meatballs","beef_bell","gears","pocketwatch_warp"}
 for i,g in ipairs(groups) do
  local idx=i
  local b,t=btn(r,-507,200-(i-1)*57,176,50,g[1],function()
   self.group=idx;rawset(_G,"MQ4_LAST_GROUP",idx);self.top=1;self.darmed=nil;self:Refresh()
  end)
  self.tabs[i]=b;t:SetPosition(18,0,0)
  fit(t,g[1],130,36,28,21)
  local bind=rawget(_G,"MQ4_ICON_BIND");if bind then pcall(bind,b,tabart[i],-66,0,33) end
 end
 rect(r,100,-239,996,1,{.32,.42,.39,1})
 btn(r,-515,-300,150,52,"HUD / Вид",function() self:OpenMover() end,{.22,.32,.33,1})
 btn(r,-333,-300,170,52,"Макросы",function() self:RunRunner() end,{.30,.43,.35,1})
 btn(r,-130,-300,92,52,"‹",function() self.top=math.max(1,self.top-4);self:Refresh() end)
 self.pgt=txt(r,0,-300,30,"1 / 1")
 btn(r,130,-300,92,52,"›",function() self.top=self.top+4;self:Refresh() end)
 btn(r,331,-300,148,52,"Совместная",function()
  local open=rawget(_G,"MQ197_COOP");if open then open() else self:Msg("Совместная игра недоступна.") end
 end)
 btn(r,518,-300,160,52,"Диагностика",function() local diag=rawget(_G,"MQ193_DIAG");if diag then diag() end end)
 self.msg=txt(r,100,-262,25,"Выбери раздел и команду",{.86,.91,.85,1})
 if self.msg.SetRegionSize then self.msg:SetRegionSize(995,36);self.msg:SetHAlign(ANCHOR_MIDDLE) end
 self.localFirst=true
 self:Refresh()
end
]==]
-- All patched functions are defined before open() invokes the constructor.
local ca=r:find("local CS = Class(Screen, function(self)",1,true)
local cb=r:find("function CS:Reload()",1,true)
local oa=r:find("local function open()",1,true)
if ca and cb and oa and ca<cb and cb<oa then
 r=r:sub(1,ca-1)..constructor..r:sub(cb,oa-1)..ui..build..r:sub(oa)
 local oldcallback='rawset(_G, "MW_BP_OPENING", false)\n        if not body then'
 local aa,bb=r:find(oldcallback,1,true)
 if aa then r=r:sub(1,aa-1)..'rawset(_G, "MW_BP_OPENING", false)\n        if not self.inst or not self.inst:IsValid() or TheFrontEnd:GetActiveScreen()~=self then return end\n        if not body then'..r:sub(bb+1) end
 local checked,why=loadstring(r);if not checked then menuFail("Ошибка шаблона: "..tostring(why));return end
else menuFail("Несовместимая версия меню");return end
local os1=r:find("local function open()",1,true)
if not os1 then menuFail("Не найден запуск меню");return end
local safeopen=[==[
local function open()
 local owner=ThePlayer
 local ticket={};rawset(_G,"MQ4_SAFE_OPEN_TICKET",ticket);rawset(_G,"MW_CSS_OPENING",true)
 local function current() return rawget(_G,"MQ4_SAFE_OPEN_TICKET")==ticket and ThePlayer==owner and owner and owner:IsValid() end
 local function fail(e)
  if not current() then return end
  rawset(_G,"MQ4_SAFE_OPEN_TICKET",nil);rawset(_G,"MW_CSS_OPENING",false)
  local orphan=rawget(_G,"MW_CSS_INSTANCE");if orphan and orphan~=TheFrontEnd:GetActiveScreen() and orphan.inst and orphan.inst:IsValid() then pcall(function() orphan:Kill() end) end
  rawset(_G,"MW_CSS_INSTANCE",nil)
  Networking_SystemMessage("QoL меню: "..tostring(e))
  local fallback=rawget(_G,"MQ4_MENU_FALLBACK");if fallback and TheFrontEnd:GetActiveScreen()==owner.HUD then pcall(fallback) end
 end
 local function guard(fn,...)
  if not current() then return end
  local ok,e=pcall(fn,...);if not ok then fail(e) end
 end
 local function read(key,cb)
  local done=false
  local function finish(ok,data) if done or not current() then return end;done=true;guard(cb,ok,data) end
  owner:DoTaskInTime(5,function() if not done and current() then done=true;fail("Таймаут чтения "..key) end end)
  local ok,e=pcall(function() TheSim:GetPersistentString(key,finish) end);if not ok then fail(e) end
 end
 owner:DoTaskInTime(14,function() if current() then fail("Таймаут открытия") end end)
 read("mw_macro",function(ok1,m)
  read("mw_macro_off",function(ok2,o)
   getText(JSON_URL,"json",function(a,src) guard(function()
    if not a then fail("Список команд: "..tostring(src));return end
    local j=require("json").decode(a);assert(type(j)=="table","invalid command list")
    build(j);D.orig=ok1 and type(m)=="string" and m or ""
    D.macro,D.off,D.bak=split(ok1 and type(m)=="string" and m),split(ok2 and type(o)=="string" and o),false
    reindex()
    if TheFrontEnd:GetActiveScreen()~=owner.HUD then rawset(_G,"MQ4_SAFE_OPEN_TICKET",nil);rawset(_G,"MW_CSS_OPENING",false);return end
    TheFrontEnd:PushScreen(CS())
    rawset(_G,"MQ4_SAFE_OPEN_TICKET",nil);rawset(_G,"MW_CSS_OPENING",false)
   end) end)
  end)
 end)
end
open()
]==]
r=r:sub(1,os1-1)..safeopen
local chunk,why=loadstring(r);if not chunk then menuFail(why);return end
chunk()
end);if not okMenu then menuFail(errMenu) end end)
return
end
if k=="store" then
 local owner=ThePlayer
 if not owner or not owner:IsValid() then return end
 local cache=rawget(_G,"MQ4_MODULE_CACHE")
 assert(cache and cache.mq200_store,"Установи QoL R49 повторно")
 assert(loadstring(cache.mq200_store))()(on)
 return
end
if k=="kitchen" then
local p=ThePlayer
if not p then return end
p._mqkitchenreq=(p._mqkitchenreq or 0)+1;local token=p._mqkitchenreq
local cache=rawget(_G,"MQ4_MODULE_CACHE")
 if cache and cache.mq187_kitchen then assert(loadstring(cache.mq187_kitchen))()(on);return end
 TheSim:GetPersistentString("mq187_kitchen",function(ok,t)
 if ThePlayer~=p or p._mqkitchenreq~=token or not p:IsValid() then return end
 local a,e=pcall(function() assert(ok and t,"Установи QoL 1.8.7 повторно");assert(loadstring(t))()(on) end)
 if not a then Networking_SystemMessage(tostring(e)) end
end)
return
end
local function loadCommand(pack)
 local owner=ThePlayer;if not owner or not owner.HUD then return end
 owner._mq4requests=owner._mq4requests or {}
 local requests=owner._mq4requests;local ticket={};requests[k]=ticket
  local cache=rawget(_G,"MQ4_MODULE_CACHE")
  if cache and cache[pack] then assert(loadstring(cache[pack]))()(k,on,restoreoff);return end
 TheSim:GetPersistentString(pack,function(ok,t)
  if ThePlayer~=owner or owner._mq4requests~=requests or requests[k]~=ticket or not owner:IsValid() then return end
  local a,e=pcall(function() assert(ok and t,"QoL: module missing");assert(loadstring(t))()(k,on,restoreoff) end)
  if not a then Networking_SystemMessage(tostring(e)) end
 end)
end
if ({till=true,farm=true,crop=true,smartpot=true,book=true})[k] then loadCommand((k=="farm" or k=="crop") and "mq187_plant" or "mq187_farm");return end
if ({localburn=true,day=true,gather=true,speed=true,fishing=true,heal=true})[k] then loadCommand("mq187_client");return end
local p=assert(ThePlayer,'Enter your world first')
local h=ChatHistory
local Q=p._mq4 or {}
p._mq4=Q
local function note(s)
 s=tostring(s or "");if s:match(' enabled$') or s:match(' off$') then return end
 local log=rawget(_G,"MQ193_LOG");if log then log("QoL",s) else print("QoL: "..s) end
end
local function cancel(t,key) if t[key] then t[key]:Cancel();t[key]=nil end end
local function kill(w) if w and w.inst and w.inst:IsValid() then w:Kill() end end
local function text(w,size,s,font) local t=w:AddChild(require('widgets/text')(font or CHATFONT or UIFONT or NUMBERFONT,size,s));t:SetClickable(false);return t end
local function panel(name,anchor,y)
local w=p.HUD:AddChild(require('widgets/widget')(name));w:SetHAnchor(ANCHOR_MIDDLE);w:SetVAnchor(anchor);w:SetPosition(0,y,0);w:SetClickable(false);w:Hide();return w
end
-- Anchor belongs to a stationary parent; the actual panel has ordinary local
-- position and scale, exactly as the mover expects.
local function movablePanel(key,name,y)
local root=p.HUD:AddChild(require('widgets/widget')(name..'Anchor'))
root:SetHAnchor(ANCHOR_MIDDLE);root:SetVAnchor(ANCHOR_TOP);root:SetPosition(0,0,0);root:SetClickable(false)
local w=root:AddChild(require('widgets/widget')(name))
w:SetPosition(0,y,0);w:SetClickable(false);w:Hide()
Q[key..'root']=root
return w
end
local function icon(w,prefab,x,y,size,slot)
local I=require('widgets/image')
if slot then
local ok,b=pcall(function() return w:AddChild(I('images/hud.xml','equip_slot.tex')) end)
if ok and b then b:SetPosition(x,y,0);b:ScaleToSize(size+4,size+4);b:SetTint(1,1,1,.20);b:SetClickable(false) end
end
local bind=rawget(_G,"MQ4_ICON_BIND")
if bind then return bind(w,prefab,x,y,size) end
local t=text(w,15,'');t:SetPosition(x,y,0)
local function set(n) t:SetString(n and n:sub(1,4):upper() or '') end
set(prefab)
return set
end
local function editing() return rawget(_G,'MW_BP_SCREEN')~=nil end
local function actionready()
 local gate=rawget(_G,"MQ44_ALLOW");if gate and not gate(p,k,true) then return nil end
 if p._mqpause or p:HasTag('playerghost') or editing() or TheFrontEnd:GetActiveScreen()~=p.HUD or (p._mq7 and p._mq7.farmoptions) or ((p._mqstore and p._mqstore.active) or (p._mqkitchen and (p._mqkitchen.active or p._mqkitchen.options or p._mqkitchen.guideOpen))) then return nil end
 local inv=p.replica.inventory;local pc=p.components.playercontroller
 if not inv or not pc or not pc:IsEnabled() or pc:IsBusy() or pc:IsDoingOrWorking() or pc.placer or pc.deployplacer or pc.directwalking or pc.dragwalking or p:HasTag("moving") or inv:GetActiveItem() or inv:IsHeavyLifting() or p:GetBufferedAction() then return nil end
 local a=p._mq178r
 if a and a.heal and a.heal.wait then return nil end
 return pc,inv
end
local function netid(e)
 if not e then return nil end
 if TheWorld.ismastersim then return e.GUID end
 if not e.Network then return nil end
 local ok,id=pcall(function() return e.Network:GetNetworkID() end);id=ok and tonumber(id) or nil
 return id and id>0 and id or nil
end
local function visible(w,hasdata)
w._mq4present=not not hasdata
local want=hasdata or editing();if want then if w.shown==false then w:Show() end else if w.shown~=false then w:Hide() end end
end
local function register(w,key)
p[key]=w;w.MW_bs=.84;w:SetScale(w.MW_bs,w.MW_bs,w.MW_bs)
local function valid() return p[key]==w and w.inst and w.inst:IsValid() end
local restore=rawget(_G,'MQ4_HUD_RESTORE');if restore then restore(p,key,w);return end
TheSim:GetPersistentString('mw_bp_pos',function(ok,s)
if not valid() or not ok or not s then return end
for line in s:gmatch('[^\n]+') do
local k,x,y=line:match('^([^=]+)=([%-%d%.]+),([%-%d%.]+)$')
if k==key and tonumber(x) and tonumber(y) then w:SetPosition(tonumber(x),tonumber(y),0);break end
end
end)
TheSim:GetPersistentString('mw_bp_mult',function(ok,s)
if not valid() or not ok or not s then return end
for line in s:gmatch('[^\n]+') do
local k,v=line:match('^([^=]+)=([%d%.]+)$')
if k==key and tonumber(v) then local m=math.max(.35,math.min(2.5,tonumber(v)));w.MW_mult=m;w:SetScale(w.MW_bs*m,w.MW_bs*m,w.MW_bs*m);break end
end
end)
end
local function tick(key,interval,fn)
cancel(Q,key)
Q[key]=p:DoPeriodicTask(interval,function()
 if ThePlayer~=p or not p:IsValid() then cancel(Q,key);return end
 local ok,e=pcall(fn)
 if not ok then
  cancel(Q,key);note(key..': '..tostring(e))
  local apply=rawget(_G,"MQ4_APPLY_NOW")
  if apply then local yes,why=pcall(apply,k,false);if not yes then note("Остановка "..k..": "..tostring(why)) end end
 end
end,0)
end
local function deliver(m)
 if ThePlayer~=p or not p:IsValid() or type(m)~='string' then return end
 local id=m:sub(1,4)
 if id=='M5X:' then
  local key,payload=m:sub(5):match('^([^:]+):(.*)$')
  local fn=Q.handlers and Q.handlers[key]
  if fn then
   if payload:sub(1,6)=="error:" then
    note(key..": "..payload:sub(7))
    if key=="food" then Q.foodvalues={};Q.handlers.food=nil
    else local apply=rawget(_G,"MQ4_APPLY_NOW");if apply then pcall(apply,key,false) end end
    return
   end
   local ok,e=pcall(fn,payload)
   if not ok then note(key..': '..tostring(e));local apply=rawget(_G,"MQ4_APPLY_NOW");if apply then pcall(apply,key,false) end end
  end
 elseif id=='M4B:' or id=='M4F:' then
  local w=Q[id=='M4B:' and 'boss' or 'beef']
  if w and w.recv then
   local payload=m:sub(5);local key=id=="M4F:" and "beef" or "boss"
   local ok,e
   if payload:sub(1,6)=="error:" then ok=false;e=payload:sub(7) else ok,e=pcall(w.recv,w,payload) end
   if not ok then w:Hide();note(key..": "..tostring(e));local apply=rawget(_G,"MQ4_APPLY_NOW");if apply then pcall(apply,key,false) end end
  end
 end
end
local function remote(code,subscription,on)
 local b=rawget(_G,"MQ192_BRIDGE")
 if b and b.mode=="guest" then
  b.deliver=deliver
  return subscription and b.subscribe and b.subscribe(subscription,on==true) or false
 end
 if TheWorld.ismastersim then
  local compiled=assert(loadstring('return function(p,_mq_emit) local _mq_local=true;'..code..' end'))
  compiled()(p,deliver);return true
 end
 local bridge=rawget(_G,'MQ192_BRIDGE')
 if not bridge or not bridge.ready or not bridge.ready() then return false end
 bridge.deliver=deliver
 return bridge.send(code)
end
local function hook() end
local function server(key,period,prefix,scan)
local code='if not p then return end; if p.'..key..' then p.'..key..':Cancel();p.'..key..'=nil end;'
if scan then code=code..'local function scan() '..scan..' end;local last,lastsent; p.'..key..'=p:DoPeriodicTask('..period..',function() local ok,m=pcall(scan);if not ok then m="error:"..tostring(m);p.'..key..':Cancel();p.'..key..'=nil end;if m~=last or ('..tostring(prefix~='M5X:food:')..' and m~="none" and m~="" and (not lastsent or GetTime()-lastsent>=5)) then last=m;lastsent=GetTime();_mq_emit('..string.format('%q',prefix)..'..m) end end,0)' end
if not remote(code,k,scan~=nil) and scan and k~="food" then error("Нет приватной связи с сервером") end
end
local function watchdog(w)
p:DoTaskInTime(6,function() if Q[k]==w and not w.got then note(k..': нет данных от сервера') end end)
end
local function name(n) return STRINGS.NAMES[n:upper()] or n end
local availability=rawget(_G,"MQ4_AVAILABLE")
if on and availability and not availability(k) then
 error("Приватная связь с сервером ещё не подтверждена.")
end
if k=='boss' then
Q.handlers=Q.handlers or {};Q.handlers.boss=nil;server('_mq192boss',.25,'M5X:boss:');cancel(Q,'anim');cancel(p,'_epanim');cancel(p,'_bossTask');if p._bHUD and p._bHUD~=Q.boss then kill(p._bHUD) end
kill(Q.boss);kill(Q.bossroot);Q.boss=nil;Q.bossroot=nil;p._bHUD=nil;Q.bosstarget=nil;Q.bosstargetid=nil
if not on then return end
local Widget=require('widgets/widget');local Image=require('widgets/image')
local root=p.HUD:AddChild(Widget('EpicBossAnchor'));root:SetHAnchor(ANCHOR_MIDDLE);root:SetVAnchor(ANCHOR_BOTTOM);root:SetScaleMode(SCALEMODE_PROPORTIONAL);root:SetPosition(0,0,0);root:SetClickable(false);Q.bossroot=root
local w=root:AddChild(Widget('EpicBossBar'));w:SetPosition(0,190,0);w:SetClickable(false);Q.boss=w;register(w,'_bHUD')
local width=500;local height=22
local function rect(x,y,a,b,r,g,bl,alpha)
 local im=w:AddChild(Image('images/global.xml','square.tex'));im:SetPosition(x,y,0);im:SetSize(a,b);im:SetTint(r,g,bl,alpha or 1);im:SetClickable(false);return im
end
local function fill(im,f,h,y)
 f=math.max(0,math.min(1,f));local n=width*f;im:SetSize(math.max(.1,n),h);im:SetPosition(-width/2+n/2,y or 0,0);if n<=0 then im:Hide() else im:Show() end
end
rect(0,-2,width+18,36,.035,.025,.02,.72)
local edge=rect(0,0,width+10,height+10,.53,.39,.23,1)
rect(0,0,width+6,height+6,.09,.065,.045,1)
rect(0,0,width,height,.105,.075,.075,.98)
local trail=rect(0,0,width,height,.80,.48,.18,1)
local fg=rect(0,0,width,height,.64,.13,.10,1)
local shine=rect(0,7,width,3,1,.87,.68,.22)
local flash=rect(0,0,width,height,1,.78,.56,0)
-- Show actual health-trigger thresholds, never invented combat phases.
local marks={}
for i=1,8 do marks[i]=rect(0,0,2,height+2,.98,.79,.43,.85);marks[i]:Hide() end
local function thresholds(values)
 table.sort(values)
 for i,m in ipairs(marks) do if values[i] then m:SetPosition(-width/2+width*values[i],0,0);m:Show() else m:Hide() end end
end
for _,side in ipairs({-1,1}) do
 rect(side*(width/2+8),0,5,28,.67,.49,.28,1)
 rect(side*(width/2+20),0,9,2,.56,.39,.23,.95)
end
local title=text(w,30,'',CHATFONT or UIFONT or HEADERFONT);title:SetPosition(-15,32,0);title:SetColour(1,.93,.80,1);if title.SetRegionSize then title:SetRegionSize(395,38);title:SetHAlign(ANCHOR_MIDDLE) end
local hp=text(w,24,'',NUMBERFONT or CHATFONT);hp:SetPosition(0,0,0);hp:SetColour(1,.96,.85,1)
local hpShadow=text(w,24,'',NUMBERFONT or CHATFONT);hpShadow:SetPosition(1,-1,0);hpShadow:SetColour(.08,.04,.035,1);hp:MoveToFront()
local pct=text(w,20,'',NUMBERFONT or CHATFONT);pct:SetPosition(width/2-3,32,0);pct:SetColour(.85,.76,.62,1)
local palettes={
 deerclops={.26,.55,.72},bearger={.61,.39,.18},dragonfly={.82,.29,.12},beequeen={.82,.55,.12},moose={.56,.40,.22},
 antlion={.76,.49,.20},klaus={.66,.20,.27},toadstool={.39,.58,.32},toadstool_dark={.46,.24,.63},
 minotaur={.53,.39,.69},stalker_atrium={.46,.32,.72},malbatross={.23,.57,.65},crabking={.24,.47,.77},
 alterguardian_phase1={.39,.67,.75},alterguardian_phase2={.46,.73,.85},alterguardian_phase3={.56,.80,.86},
 daywalker={.50,.24,.38},daywalker2={.62,.31,.22},mutateddeerclops={.31,.75,.83},mutatedbearger={.40,.73,.75},
 mutatedwarg={.38,.73,.80},shadowthrall_hands={.51,.25,.64},shadowthrall_horns={.51,.25,.64},shadowthrall_wings={.51,.25,.64},
 shadowthrall_mouth={.51,.25,.64},sharkboi={.30,.57,.75},warg={.68,.22,.15},spat={.54,.35,.17},leif={.32,.50,.23},leif_sparse={.32,.50,.23},spiderqueen={.62,.25,.45},lordfruitfly={.53,.65,.25}
}
local function fmt(n) local str=tostring(math.max(0,math.floor(n+.5)));return (str:reverse():gsub('(%d%d%d)','%1 '):reverse():gsub('^ ','')) end
local target,goal,v,tail,hold,flashTime,heal;local prevLabel;local color={.69,.16,.12}
local current
Q.handlers.boss=function(m)
 if m=='none' or m=='' or m:sub(1,6)=='error:' then current=nil;Q.bosstargetid=nil;return end
 local n,id,a,b,ph=m:match('^([%w_]+)|(%d+)|([%d%.]+)|([%d%.]+)|(.*)$')
 id,a,b=tonumber(id),tonumber(a),tonumber(b)
 if not n or not id or not a or not b or b<=0 then return end
 local values={};for v in ph:gmatch('[%d%.]+') do local x=tonumber(v);if x and x>0 and x<1 then values[#values+1]=x end end
 current={n=n,id=id,a=a,b=b,ph=values,last=GetTime()}
end
server('_mq192boss',.25,'M5X:boss:',[=[
local x,y,z=p.Transform:GetWorldPosition();local pc=p.components.combat;local best,score
local extra={warg=true,spat=true,leif=true,leif_sparse=true,spiderqueen=true,lordfruitfly=true,daywalker=true,daywalker2=true,crabking=true,malbatross=true,klaus=true,shadowthrall_hands=true,shadowthrall_horns=true,shadowthrall_wings=true,shadowthrall_mouth=true,sharkboi=true}
for _,e in ipairs(TheSim:FindEntities(x,y,z,30,{'_combat'},{'INLIMBO','player','isdead'})) do
 local h=e.components.health
 if h and not h:IsDead() and h.maxhealth>0 and (e:HasTag('epic') or extra[e.prefab]) then
  local d=p:GetDistanceSqToInst(e);local c=e.components.combat
  if pc and pc.target==e then d=d-4000 elseif c and c.target==p then d=d-2000 elseif p._mq192bossid==e.GUID then d=d-350 end
  if not score or d<score then best,score=e,d end
 end
end
if not best then p._mq192bossid=nil;return 'none' end
p._mq192bossid=best.GUID
local id=_mq_local and best.GUID or (best.Network and tonumber(best.Network:GetNetworkID()))
if not id or id<=0 then return 'none' end
local h=best.components.health;local ph={};local t=best.components.healthtrigger
for n in pairs(t and t.triggers or {}) do if type(n)=='number' and n>0 and n<1 then ph[#ph+1]=n end end
table.sort(ph);for i,n in ipairs(ph) do ph[i]=string.format('%.3f',n) end
return string.format('%s|%d|%.0f|%.0f|%s',best.prefab,id,math.max(0,h.currenthealth),h.maxhealth,table.concat(ph,','))
]=])
visible(w,false)
tick('anim',.033,function()
 if p:HasTag('playerghost') then target=nil;Q.bosstargetid=nil;visible(w,false);return end
 local now=GetTime();local data=current
 if not data or now-data.last>8 then target=nil;Q.bosstargetid=nil;visible(w,false);return end
 if data.id~=target then
  target=data.id;goal=nil;v=nil;tail=nil;hold=0;flashTime=0;prevLabel=nil
  color=palettes[data.n] or {.69,.16,.12}
  title:SetString(name(data.n));thresholds(data.ph);edge:SetTint(.38+color[1]*.32,.27+color[2]*.27,.18+color[3]*.27,1)
 end
 Q.bosstargetid=target;local a,b=data.a,data.b
 local g=math.max(0,math.min(1,a/b))
 if not goal then goal=g;v=g;tail=g;hold=0;flashTime=0 end
 if g<goal then tail=math.max(tail,v,goal);hold=now+.32;flashTime=now+.22;heal=false
 elseif g>goal then tail=g;flashTime=now+.22;heal=true end
 goal=g;v=v+(goal-v)*.30;if math.abs(v-goal)<.0005 then v=goal end
 if now>=hold then tail=tail+(goal-tail)*.075 end;tail=math.max(v,tail)
 local t=math.max(0,math.min(1,(flashTime-now)/.22))
 fill(trail,tail,height);fill(fg,v,height);fill(shine,v,3,7)
 fg:SetTint(color[1],color[2],color[3],1)
 if heal then flash:SetTint(.42,.91,.48,t*.35) else flash:SetTint(1,.78,.58,t*.30) end
 local label=fmt(a)..' / '..fmt(b)
 if label~=prevLabel then prevLabel=label;hp:SetString(label);hpShadow:SetString(label);pct:SetString(string.format('%.0f%%',g*100)) end
 visible(w,true)
end)
elseif k=='mobhp' then
Q.handlers=Q.handlers or {};Q.handlers.mobhp=nil;server('_mq192mob',.4,'M5X:mobhp:');cancel(Q,'mobhptask');kill(Q.mobhp);Q.mobhp=nil;p._mq4mobhp=nil
if not on then return end
local Widget=require('widgets/widget');local Image=require('widgets/image')
local controls=assert(p.HUD.controls,'Нет слоя HUD')
local root=controls:AddChild(Widget('SilentMobHP'));root:SetPosition(0,0,0);root:SetClickable(false);root:MoveToBack();Q.mobhp=root;p._mq4mobhp=root
local bars={};local entries={};local nextScan=0
local function box(b,r,g,bl,a) local im=b:AddChild(Image('images/global.xml','square.tex'));im:SetTint(r,g,bl,a or 1);im:SetClickable(false);return im end
local function mk()
 local b=root:AddChild(Widget('MobHP'));b:SetClickable(false)
 b.edge=box(b,.11,.08,.07,1);b.bg=box(b,.16,.11,.12,.9);b.trail=box(b,.93,.57,.19,1);b.fill=box(b,.72,.24,.15,1)
 b.label=text(b,21,'',NUMBERFONT or CHATFONT);b.label:SetPosition(0,15,0);b.label:SetColour(1,.96,.86,1)
 return b
end
local snapshot={};local received=0
Q.handlers.mobhp=function(m)
 local data={}
 for id,k,a,b in m:gmatch('(%d+),(%d+),(%d+),(%d+);') do
  id,k,a,b=tonumber(id),tonumber(k),tonumber(a),tonumber(b);if b>0 then data[id]={k=k,a=a,b=b} end
 end
 snapshot=data;received=GetTime()
end
server('_mq192mob',.35,'M5X:mobhp:',[=[
local x,y,z=p.Transform:GetWorldPosition();local candidates={}
for _,e in ipairs(TheSim:FindEntities(x,y,z,30,{'_health'},{'INLIMBO','playerghost','wall','structure','isdead'})) do
 local h=e.components.health
 if e~=p and e:IsValid() and e.prefab and e.prefab:sub(1,4)~='boat' and e.prefab:sub(-6)~='eplant' and h and not h:IsDead() and h.maxhealth>0 then
  candidates[#candidates+1]={e=e,d=p:GetDistanceSqToInst(e)}
 end
end
table.sort(candidates,function(a,b) if a.d==b.d then return a.e.GUID<b.e.GUID end;return a.d<b.d end)
local out={}
for i=1,math.min(40,#candidates) do
 local e=candidates[i].e;local h=e.components.health;local f,c=e.components.follower,e.components.combat
 local k=e:HasTag('player') and 1 or f and f.leader==p and 2 or c and c.target==p and 5 or e:HasTag('hostile') and 4 or 3
 local id=_mq_local and e.GUID or (e.Network and tonumber(e.Network:GetNetworkID()))
 if id and id>0 then out[#out+1]=string.format('%d,%d,%.0f,%.0f;',id,k,math.max(0,h.currenthealth),h.maxhealth) end
end
return #out>0 and table.concat(out) or 'none'
]=])
tick('mobhptask',.033,function()
 if p:HasTag('playerghost') or TheFrontEnd:GetActiveScreen()~=p.HUD then root:Hide();return end;root:Show()
 local now=GetTime();if now-received>8 then snapshot={} end
 if now>=nextScan then
  nextScan=now+.25;entries={};local x,y,z=p.Transform:GetWorldPosition()
  for _,e in ipairs(TheSim:FindEntities(x,y,z,32,{'_health'},{'INLIMBO','playerghost','wall','structure','isdead'})) do
   local id=netid(e);if id and snapshot[id] then entries[id]=e end
  end
  for id,b in pairs(bars) do if not entries[id] then kill(b);bars[id]=nil end end
 end
 local sw,sh=TheSim:GetScreenSize();local origin=controls:GetWorldPosition();local scale=controls:GetScale()
 if not origin or not scale or not scale.x or not scale.y or math.abs(scale.x)<.001 or math.abs(scale.y)<.001 then root:Hide();return end
 for id,e in pairs(entries) do
  local d=snapshot[id];local a,m=d and d.a,d and d.b
  if not e:IsValid() or not a or Q.bosstargetid==id then if bars[id] then bars[id]:Hide() end
  else
   local b=bars[id] or mk();bars[id]=b
   local x,y,z=e.Transform:GetWorldPosition();local h=2.3
   if e:HasTag('smallcreature') or e:HasTag('bird') then h=1.6 end
   if e:HasTag('epic') and e.GetPhysicsRadius then local ok,r=pcall(e.GetPhysicsRadius,e,0);if ok and type(r)=='number' then h=math.max(3,math.min(5.5,2.1+r)) end end
   local sx,sy=TheSim:GetScreenPos(x,y+h,z)
   if type(sx)=='number' and type(sy)=='number' and sx>=45 and sy>=25 and sx<=sw-45 and sy<=sh-35 then
    local f=math.max(0,math.min(1,a/m));local width=e:HasTag('epic') and 100 or 70;local height=8
    b.v=b.v or f;b.tail=b.tail or f;b.goal=b.goal or f
    if f<b.goal then b.tail=math.max(b.tail,b.v,b.goal);b.hold=now+.25 elseif f>b.goal then b.tail=f end
    b.goal=f;b.v=b.v+(f-b.v)*.35;if now>=(b.hold or 0) then b.tail=b.tail+(f-b.tail)*.12 end;b.tail=math.max(b.tail,b.v)
    b.edge:SetSize(width+4,height+4);b.bg:SetSize(width,height)
    local function draw(im,fraction) im:SetSize(math.max(.1,width*fraction),height);im:SetPosition(-width/2+width*fraction/2,0,0) end
    draw(b.trail,b.tail);draw(b.fill,b.v)
    if d.k==1 then b.fill:SetTint(.30,.59,.89,1)
    elseif d.k==2 then b.fill:SetTint(.27,.72,.36,1)
    elseif d.k==5 then b.fill:SetTint(.86,.18,.12,1)
    elseif d.k==4 then b.fill:SetTint(.65,.20,.17,1)
    else b.fill:SetTint(.58,.65,.45,1) end
    local label=math.ceil(a)..'/'..math.ceil(m);if label~=b.last then b.last=label;b.label:SetString(label) end
    b:SetPosition((sx-origin.x)/scale.x,(sy-origin.y)/scale.y,0);b:Show()
   else b:Hide() end
  end
 end
end)
elseif k=='mountstats' then
Q.handlers=Q.handlers or {};Q.handlers.mountstats=nil;server('_mq192mount',.5,'M5X:mountstats:');cancel(Q,'mountstatstask');kill(Q.mountstats);kill(Q.mountstatsroot);Q.mountstats=nil;Q.mountstatsroot=nil;p._mq4mountstats=nil
if not on then return end
local Widget=require('widgets/widget');local Image=require('widgets/image')
local root=p.HUD:AddChild(Widget('SilentMountAnchor'));root:SetHAnchor(ANCHOR_RIGHT);root:SetVAnchor(ANCHOR_BOTTOM);root:SetScaleMode(SCALEMODE_PROPORTIONAL);root:SetPosition(0,0,0);root:SetClickable(false);Q.mountstatsroot=root
local w=root:AddChild(Widget('SilentMountStats'));w:SetPosition(-210,215,0);w:SetClickable(false);Q.mountstats=w;register(w,'_mq4mountstats')
local function rect(x,y,a,b,r,g,bl,alpha) local im=w:AddChild(Image('images/global.xml','square.tex'));im:SetPosition(x,y,0);im:SetSize(a,b);im:SetTint(r,g,bl,alpha or 1);im:SetClickable(false);return im end
rect(0,0,298,110,.08,.05,.06,.88);rect(0,52,298,2,.56,.40,.25,1)
icon(w,'beef_bell',-119,26,38,false)
local title=text(w,24,'Бифало');title:SetPosition(20,33,0);title:SetColour(1,.93,.80,1)
local health=text(w,22,'');health:SetPosition(20,7,0)
rect(0,-12,272,10,.23,.12,.13,1)
local fg=rect(0,-12,272,10,.35,.72,.36,1)
local tame=text(w,20,'');tame:SetPosition(0,-29,0);tame:SetColour(.92,.85,.77,1)
local saddle=text(w,19,'');saddle:SetPosition(0,-48,0);saddle:SetColour(.86,.78,.70,1)
local tendency={RIDER='Ездовой',ORNERY='Боевой',PUDGY='Пухлый',DEFAULT='Обычный'}
local data,last
Q.handlers.mountstats=function(msg)
 last=GetTime();local a,b,tame,tn,sd,remain=msg:match('^([%d%.]+)|([%d%.]+)|([%-%d%.]+)|([%w_]+)|([%w_]*)|([%-%d%.]+)$')
 if not a then data=nil;return end
 data={a=tonumber(a),b=tonumber(b),tame=tonumber(tame),tn=tn,sd=sd,remain=tonumber(remain)}
end
server('_mq192mount',.5,'M5X:mountstats:',[=[
local r=p.components.rider;local m=r and r:GetMount()
if not m or not m:IsValid() or m.prefab~='beefalo' then return 'none' end
local c=m.components;local h,d=c.health,c.domesticatable
if not h or h.maxhealth<=0 then return 'none' end
local tn=m.tendency;if (not tn or tn=='DEFAULT') and d then local best=0;for k,v in pairs(d.tendencies or {}) do if type(v)=='number' and v>best then best=v;tn=k end end end
local sd=c.rideable and c.rideable.saddle
local rem=m._bucktask and GetTaskRemaining and GetTaskRemaining(m._bucktask)
return string.format('%.0f|%.0f|%.1f|%s|%s|%.0f',h.currenthealth,h.maxhealth,d and d:GetDomestication()*100 or -1,tn or 'DEFAULT',sd and sd.prefab or '',type(rem)=='number' and rem or -1)
]=])
visible(w,false)
tick('mountstatstask',.25,function()
 local d=data
 if not d or GetTime()-(last or 0)>8 or not d.b or d.b<=0 then visible(w,false);return end
 local frac=math.max(0,math.min(1,d.a/d.b));fg:SetSize(math.max(.1,272*frac),10);fg:SetPosition(-136+136*frac,-12,0)
 health:SetString(string.format('HP %.0f / %.0f',d.a,d.b));fg:SetTint(frac>.25 and .35 or .82,frac>.25 and .72 or .24,.25,1)
 tame:SetString((d.tame>=0 and string.format('%.0f%%',d.tame) or '—')..'  •  '..(tendency[d.tn] or d.tn))
 local timer=d.remain>=0 and math.ceil(math.max(0,d.remain-(GetTime()-last)))..'с' or '—'
 local label=d.sd~='' and name(d.sd) or 'Без седла';saddle:SetString(label..'  •  '..timer);visible(w,true)
end)
elseif k=='beef' then
cancel(Q,'beefvis')
if Q.beef then kill(Q.beef);Q.beef=nil end
kill(Q.beefroot);Q.beefroot=nil;p._mq4beef=nil;p._mq4beef2=nil
if p._mwbh then kill(p._mwbh);p._mwbh=nil end
if p._bt then cancel(p,'_bt');if p._bw then kill(p._bw);p._bw=nil end end
if not on then server('_bs',3,'M4F:');note('Beefalo HUD off');return end
hook();local w=movablePanel('beef','BeefaloHUD',-125);Q.beef=w
local style=rawget(_G,'MQ4_THEME_CARD');if style then pcall(style,w,0,0,456,76) end
local vals={};local names={'Приручение','Послушание','Сытость'};local icons={'beef_bell','saddle_basic','cutgrass'}
for i=1,3 do
local x=(i-2)*142
icon(w,icons[i],x-40,-13,36,false)
local caption=text(w,24,names[i]);caption:SetPosition(x,22,0);caption:SetColour(.87,.91,.80,1)
vals[i]=text(w,29,'--');vals[i]:SetPosition(x+22,-13,0)
end
w.hasdata=false
function w:recv(m)
self.got=true;self.last=GetTime()
local a,b,c=m:match('^Tame ([%d%.]+)%% | Obey ([%d%.]+)%%\nFood ([%d%.]+)%%$')
self.hasdata=a~=nil
local v={tonumber(a),tonumber(b),tonumber(c)}
for i=1,3 do
local n=v[i];vals[i]:SetString(n and string.format(i==1 and '%.2f%%' or '%.0f%%',n) or '--')
if n and ((i==2 and n<50) or (i==3 and n<25)) then vals[i]:SetColour(1,.36,.25,1)
else vals[i]:SetColour(.94,.94,.87,1) end
end
if m:sub(1,6)=='error:' then note(m) end
visible(self,self.hasdata)
end
register(w,'_mq4beef2');visible(w,false)
tick('beefvis',.5,function() if w.hasdata and GetTime()-(w.last or 0)>12 then w.hasdata=false end;visible(w,w.hasdata) end)
server('_bs',3,'M4F:',[=[local x,y,z=p.Transform:GetWorldPosition();local b,k;for _,e in ipairs(TheSim:FindEntities(x,y,z,30,{'beefalo'},{'INLIMBO'})) do local c=e.components;if e.prefab=='beefalo' and c.domesticatable and c.hunger and (not c.health or not c.health:IsDead()) then local q=p:GetDistanceSqToInst(e);if e.GetBeefBellOwner and e:GetBeefBellOwner()==p then q=q-1000 end;if p.components.rider and p.components.rider:GetMount()==e then q=q-2000 end;if not k or q<k then b,k=e,q end end end;if not b then return 'none' end;local d=b.components.domesticatable;return string.format('Tame %.2f%% | Obey %.0f%%\nFood %.0f%%',d:GetDomestication()*100,d:GetObedience()*100,b.components.hunger:GetPercent()*100)]=]);watchdog(w)
elseif k=='cook' then
cancel(Q,'cooktask');kill(Q.cook);Q.cook=nil;kill(Q.cookroot);Q.cookroot=nil;p._mq4cook=nil;p._mq4cook2=nil
if not on then note('Craft Pot off');return end
local cooking=require('cooking');local w=movablePanel('cook','CraftPot',-305);Q.cook=w
local style=rawget(_G,'MQ4_THEME_CARD');if style then pcall(style,w,5,0,384,84) end
local dish=icon(w,'cookpot',-145,0,65,false)
local label=text(w,32,'Казан');label:SetPosition(32,16,0);label:SetColour(.87,.91,.80,1)
local sub=text(w,25,'0 / 4');sub:SetPosition(32,-19,0);sub:SetColour(.94,.94,.87,1)
register(w,'_mq4cook2')
local alias={cookedsmallmeat='smallmeat_cooked',cookedmonstermeat='monstermeat_cooked',cookedmeat='meat_cooked'}
local last
tick('cooktask',.35,function()
local inv=p.replica.inventory;local pot
if not inv then visible(w,false);return end
for key,value in pairs(inv:GetOpenContainers() or {}) do local e=type(key)=="number" and value or key;if e and (e.prefab=='cookpot' or e.prefab=='portablecookpot' or e.prefab=='archive_cookpot') then pot=e;break end end
if not pot or not pot.replica.container then
if last then dish('cookpot');label:SetString('Казан');sub:SetString('0 / 4') end
last=nil;visible(w,false);return
end
visible(w,true)
local names,tags,items={},{},{};local c=pot.replica.container
for i=1,4 do local b=c:GetItemInSlot(i);if b then local n=alias[b.prefab] or b.prefab;items[#items+1]=n;names[n]=(names[n] or 0)+1;local d=cooking.ingredients[n];if d then for key,v in pairs(d.tags or {}) do tags[key]=(tags[key] or 0)+v end end end end
local sig=tostring(pot.GUID)..':'..pot.prefab..':'..table.concat(items,',');if last==sig then return end;last=sig
local out={};if #items==4 then
local best=-math.huge
for n,r in pairs(cooking.recipes[pot.prefab] or {}) do local priority=r.priority or 0;local ok,match=pcall(r.test,pot.prefab,names,tags);if (r.weight or 1)>0 and priority>=best and ok and match then if priority>best then out={};best=priority end;out[#out+1]={n=r.name or n,r=r} end end
table.sort(out,function(a,b) return a.n<b.n end)
end
if #items<4 then
dish('cookpot');label:SetString('Казан');sub:SetString(#items..' / 4')
elseif #out==0 then dish('cookpot');label:SetString('Неизвестный рецепт');sub:SetString('4 / 4')
elseif #out==1 then
local r=out[1].r;dish(out[1].n);label:SetString(name(out[1].n))
if type(r.health)=='number' and type(r.hunger)=='number' and type(r.sanity)=='number' then sub:SetString(string.format('Зд %+.0f  Еда %+.1f  Расс %+.0f',r.health,r.hunger,r.sanity)) else sub:SetString('4 / 4') end
else
dish(out[1].n);label:SetString(name(out[1].n));sub:SetString('Вариант (+'..(#out-1)..')')
end
visible(w,true)
end)
elseif k=='light' then
cancel(Q,'lighttask');if not on then note('Auto Light off');return end
local rank={lantern=1,torch=2,lighter=3}
local nexttry=0
tick('lighttask',.75,function()
if not TheWorld.state.isnight or GetTime()<nexttry then return end
local pc,inv=actionready();if not pc or inv:GetEquippedItem(EQUIPSLOTS.HANDS) then return end
local best,score
local function scan(items)
 for _,i in pairs(items or {}) do
  if i and i:IsValid() then
   local r=rank[i.prefab];local eq=i.replica.equippable;local it=i.replica.inventoryitem
   local cls=it and it.classified;local pct=cls and cls.percentused and cls.percentused:value()
   if r and eq and eq:EquipSlot()==EQUIPSLOTS.HANDS and not eq:IsRestricted(p) and it and it:IsGrandOwner(p) and not i:HasTag('fueldepleted') and pct~=0 and (not score or r<score) then best,score=i,r end
  end
 end
end
scan(inv:GetItems());local bag=inv:GetOverflowContainer();if bag then scan(bag:GetItems()) end
if best then
 nexttry=GetTime()+2
 if pc.ismastersim then p.components.inventory:EquipActionItem(best)
 elseif RPC.EquipActionItem then SendRPCToServer(RPC.EquipActionItem,best) end
end
end)

elseif k=='food' then
Q.handlers=Q.handlers or {};Q.handlers.food=nil;Q.foodvalues=nil
local it=require('widgets/itemtile');local ib=require('widgets/inventorybar')
-- Keep original hooks reversible; the existing item description remains intact.
if not it._mq5desc then it._mq5desc=it.GetDescriptionString end
if not ib._mq5desc then ib._mq5desc=ib.GetDescriptionString end
if not on then
it.GetDescriptionString=it._mq5desc;ib.GetDescriptionString=ib._mq5desc
server('_mq5food',3,'M5X:food:');note('Food Values off');return
end
hook();Q.foodvalues={}
local recipe={};local co=require('cooking')
for _,set in pairs(co.recipes or {}) do for n,r in pairs(set) do if type(r)=='table' and type(r.health)=='number' and type(r.hunger)=='number' and type(r.sanity)=='number' then recipe[n]={r.health,r.hunger,r.sanity} end end end
local function suffix(item)
if not item or not item:IsValid() then return '' end
local q=ThePlayer and ThePlayer._mq4;if not q or not q.foodvalues then return '' end
local id=netid(item);local v=id and q.foodvalues[id];local est=false
if not v then v=recipe[item.prefab];est=true end
if not v then return '' end
return string.format('\n%sЗд %+.1f  Еда %+.1f  Расс %+.1f',est and '~ ' or '',v[1],v[2],v[3])
end
it.GetDescriptionString=function(self,...) return (it._mq5desc(self,...) or '')..suffix(self.item) end
ib.GetDescriptionString=function(self,item,...) return (ib._mq5desc(self,item,...) or '')..suffix(item) end
Q.handlers.food=function(m)
if m:sub(1,6)=='error:' then note(m);return end
local t={}
for id,a,b,c in m:gmatch('(%d+),([%-%d%.]+),([%-%d%.]+),([%-%d%.]+);') do t[tonumber(id)]={tonumber(a),tonumber(b),tonumber(c)} end
Q.foodvalues=t
end
local foodbridge=rawget(_G,"MQ192_BRIDGE");if foodbridge and foodbridge.can and not foodbridge.can("food") then note('Еда: пока только локальные оценки рецептов') end
server('_mq5food',3,'M5X:food:',[=[
local inv=p.components.inventory;if not inv then return '' end
local out,seen={},{}
local function add(i)
if not i or seen[i] then return end;seen[i]=true
local e=i.components.edible
if e and #out<100 then
local ok,a,b,c=pcall(function() return e:GetHealth(p),e:GetHunger(p),e:GetSanity(p) end)
local nid=_mq_local and i.GUID or (i.Network and tonumber(i.Network:GetNetworkID()))
if ok and type(nid)=='number' and nid>0 and type(a)=='number' and type(b)=='number' and type(c)=='number' then out[#out+1]=string.format('%d,%.1f,%.1f,%.1f;',nid,a,b,c) end
end
end
for _,i in pairs(inv.itemslots or {}) do add(i) end;add(inv:GetActiveItem())
local bag=inv:GetOverflowContainer();if bag then for _,i in pairs(bag.slots or {}) do add(i) end end
for e in pairs(inv.opencontainers or {}) do local c=e.components and e.components.container;if c then for _,i in pairs(c.slots or {}) do add(i) end end end
table.sort(out);return table.concat(out)
]=])
elseif k=='damage' then
Q.handlers=Q.handlers or {};Q.handlers.damage=nil
cancel(Q,'damageanim');kill(Q.damageroot);Q.damageroot=nil;Q.damagepop=nil
remote([=[if p._mq5damage then p:RemoveEventCallback('onhitother',p._mq5damage);p._mq5damage=nil end]=],"damage",false)
if not on then note('Damage Numbers off');return end
hook()
local controls=assert(p.HUD.controls,'Нет слоя HUD');local root=controls:AddChild(require('widgets/widget')('DamageNumbers'));root:SetPosition(0,0,0);root:SetClickable(false);Q.damageroot=root;Q.damagepop={}
Q.handlers.damage=function(m)
local id,amount=m:match('^(%d+),([%d%.]+)$');if not amount then return end
local n=tonumber(amount);if not n or n<=0 then return end
if #Q.damagepop>=8 then kill(table.remove(Q.damagepop,1).w) end
local w=text(root,38,string.format('-%.0f',n));w:SetColour(1,.75,.30,1);w:Hide()
Q.damagepop[#Q.damagepop+1]={w=w,id=tonumber(id),start=GetTime(),x=0,y=45}
end
tick('damageanim',.05,function()
if #Q.damagepop==0 then return end
if TheFrontEnd:GetActiveScreen()~=p.HUD or p:HasTag("playerghost") then for _,v in ipairs(Q.damagepop) do kill(v.w) end;Q.damagepop={};return end
local lookup
local W,H=TheSim:GetScreenSize();local origin=controls:GetWorldPosition();local scale=controls:GetScale();if not origin or not scale or math.abs(scale.x)<.001 or math.abs(scale.y)<.001 then return end
for i=#Q.damagepop,1,-1 do
local v=Q.damagepop[i];local t=GetTime()-v.start
if t>=.85 then kill(v.w);table.remove(Q.damagepop,i)
else
local target=v.target
if (not target or not target:IsValid()) and GetTime()>=(v.nextscan or 0) then
 v.nextscan=GetTime()+.25
 local x,y,z=p.Transform:GetWorldPosition()
 if not lookup then lookup={};for _,e in ipairs(TheSim:FindEntities(x,y,z,30,{'_combat'},{'INLIMBO'})) do local id=netid(e);if id then lookup[id]=e end end end
 target=lookup[v.id];v.target=target
end
if target and target:IsValid() then
local x,y,z=target.Transform:GetWorldPosition()
local ok,sx,sy=pcall(function() return TheSim:GetScreenPos(x,y+1.5,z) end)
if ok and type(sx)=='number' and type(sy)=='number' then
v.x=(sx-origin.x)/scale.x;v.y=(sy-origin.y)/scale.y;v.located=sx>=0 and sx<=W and sy>=0 and sy<=H
end
end
if v.located then v.w:Show();v.w:SetPosition(v.x+(i%3-1)*12,v.y+t*42,0);v.w:SetColour(1,.75,.30,math.min(1,(.85-t)/.22)) else v.w:Hide() end
end
end
end)
remote([=[p._mq5damage=function(_,d) local n=d and d.damageresolved;local t=d and (d.redirected or d.target);if t and type(n)=='number' and n>0 then local id=_mq_local and t.GUID or (t.Network and tonumber(t.Network:GetNetworkID()));if id and id>0 then _mq_emit('M5X:damage:'..id..','..string.format('%.1f',n)) end end end;p:ListenForEvent('onhitother',p._mq5damage)]=],"damage",true)
elseif k=='fuel' then
cancel(Q,'fueltask')
if not on then note('Auto Fuel off');return end
-- Use the ordinary inventory action, never create fuel or modify percentages.
local lamps={lantern=true};local fuels={lightbulb=1,fireflies=2}
local last=0
tick('fueltask',1,function()
local pc,inv=actionready();if not pc then return end
local lamp=inv:GetEquippedItem(EQUIPSLOTS.HANDS);if not lamp or not lamps[lamp.prefab] then return end
local n
local f=lamp.components and lamp.components.fueled
if f then n=f:GetPercent()*100 else
local ii=lamp.replica.inventoryitem;local c=ii and ii.classified
if c and c.percentused then n=c.percentused:value() end
end
if not n or n>20 or n<0 or GetTime()-last<4 then return end
local best,rank
local function scan(items) for _,i in pairs(items or {}) do local r=fuels[i.prefab];if r and i:IsValid() and (not rank or r<rank) then best,rank=i,r end end end
scan(inv:GetItems());local bag=inv:GetOverflowContainer();if bag then scan(bag:GetItems()) end
if best then
local a=pc:GetItemUseAction(best,lamp)
if a and a.target==lamp and (a.action==ACTIONS.ADDFUEL or a.action==ACTIONS.ADDWETFUEL) then
 last=GetTime()
 if pc.ismastersim then p.components.inventory:ControllerUseItemOnItemFromInvTile(lamp,best,a.action.code,a.action.mod_name)
 elseif RPC.ControllerUseItemOnItemFromInvTile then SendRPCToServer(RPC.ControllerUseItemOnItemFromInvTile,a.action.code,lamp,best,a.action.mod_name) end
end
end
end)
elseif k=='buff' or k=='fire' or k=='ride' then
local key='_mq4'..k;local task='_mq5'..k
Q.handlers=Q.handlers or {};Q.handlers[k]=nil
cancel(Q,k..'vis');kill(Q[k]);Q[k]=nil;kill(Q[k..'root']);Q[k..'root']=nil;p[key]=nil
if not on then server(task,1,'M5X:'..k..':');note(k..' off');return end
hook()
local root=p.HUD:AddChild(require('widgets/widget')('QoL'..k..'Anchor'));root:SetHAnchor(ANCHOR_LEFT);root:SetVAnchor(ANCHOR_TOP);root:SetPosition(0,0,0);root:SetClickable(false);Q[k..'root']=root
local w=root:AddChild(require('widgets/widget')('QoL'..k));Q[k]=w
local ys={fire=-148,ride=-218,buff=-290};w:SetPosition(133,ys[k],0);w:SetClickable(false)
local style=rawget(_G,'MQ4_THEME_CARD');if style then pcall(style,w,0,0,252,k=='ride' and 65 or 108) end
local icons={fire='torch',ride='saddle_basic',buff='jellybeans'}
local title={fire='Горение',ride='Езда верхом',buff='Эффекты'}
local seticon=icon(w,icons[k],-100,0,39,false)
local heading=text(w,25,title[k]);heading:SetPosition(16,k=='ride' and 20 or 39,0);heading:SetColour(.87,.91,.80,1)
local label=text(w,24,'--');label:SetPosition(17,k=='ride' and -11 or -8,0);label:SetColour(.94,.94,.87,1)
local function timefmt(n)
if not n or n<0 then return '--:--' end
n=math.ceil(n);return string.format('%d:%02d',math.floor(n/60),n%60)
end
local present=false;local last=GetTime();local received=false
local function pretty(n)
local names=STRINGS.NAMES;local v=names[n:upper()] or n:gsub('^buff_',''):gsub('_',' ')
-- Limit the number of characters without cutting multibyte names.
local cut=0;local count=0
for i in v:gmatch('()[%z\1-\127\194-\244]') do count=count+1;if count==15 then cut=i-1;break end end
return cut>0 and (v:sub(1,cut)..'…') or v
end
Q.handlers[k]=function(m)
received=true;last=GetTime()
if m:sub(1,6)=='error:' then note(m);present=false
elseif m=='none' or m=='' then present=false
else
local lines={};local first;local count=0
for name,n,state in m:gmatch('([^|;]+)|([%-%d%.]+)|([^;]+);') do
local seconds=tonumber(n);first=first or name;count=count+1
if #lines<3 then lines[#lines+1]=(k=='ride' and '' or pretty(name)..' ')..(state=='paused' and '~' or '')..timefmt(seconds) end
end
present=#lines>0
if count>3 then lines[3]=lines[3]..' +'..(count-3) end
if present then label:SetString(table.concat(lines,'\n'));if k=='fire' then seticon(first) end end
end
if not present then label:SetString('--');seticon(icons[k]) end
visible(w,present)
end
register(w,key);visible(w,false)
tick(k..'vis',.5,function() if present and GetTime()-last>8 then present=false end;visible(w,present) end)
local scan
if k=='ride' then scan=[=[
local r=p.components.rider;local m=r and r:GetMount()
if not m or m.prefab~='beefalo' then return 'none' end
local n=GetTaskRemaining(m._bucktask);if n<0 then return 'none' end
return string.format('beefalo|%.0f|live;',n)
]=]
elseif k=='fire' then scan=[=[
local inv=p.components.inventory;local out={}
local function add(e)
local f=e and e.components.fueled
if not f or f.currentfuel<=0 then return end
local rate=f.rate or 1;if f.rate_modifiers then rate=rate*f.rate_modifiers:Get() end
if rate<=0 then return end
out[#out+1]=string.format('%s|%.0f|%s;',e.prefab,f.currentfuel/rate,f.consuming and 'live' or 'paused')
end
local allowed={lantern=true,torch=true,minerhat=true,pumpkin_lantern=true, lighter=true,nightstick=true}
local seen={}
if inv then for _,slot in ipairs({EQUIPSLOTS.HANDS,EQUIPSLOTS.HEAD}) do local e=inv:GetEquippedItem(slot);if e and allowed[e.prefab] and not seen[e] then seen[e]=true;add(e) end end end
local x,y,z=p.Transform:GetWorldPosition();local best,dist
local fires={campfire=true,firepit=true,coldfire=true,coldfirepit=true,lantern=true,pumpkin_lantern=true}
for _,e in ipairs(TheSim:FindEntities(x,y,z,8,nil,{'INLIMBO'})) do local f=e.components.fueled;if fires[e.prefab] and f and f.consuming and not seen[e] then local d=p:GetDistanceSqToInst(e);if not dist or d<dist then best,dist=e,d end end end
if best then add(best) end
return #out>0 and table.concat(out) or 'none'
]=]
else scan=[=[
local d=p.components.debuffable;if not d then return 'none' end
local out={}
for name,v in pairs(d.debuffs or {}) do
local e=v.inst;local t=e and e.components.timer
if t then
local n
for key in pairs(t.timers or {}) do local sec=t:GetTimeLeft(key);if sec and sec>=0 and (not n or sec>n) then n=sec end end
if n then out[#out+1]=string.format('%s|%.0f|live;',e.prefab or name,n) end
end
end
table.sort(out);return #out>0 and table.concat(out) or 'none'
]=] end
server(task,1,'M5X:'..k..':',scan)
p:DoTaskInTime(6,function() if Q[k]==w and not received then note(k..': нет данных от сервера') end end)
else error('Unknown feature '..tostring(k)) end
note(k..' enabled')
end
]====]
local f,e=loadstring(s)
if not f then Networking_SystemMessage(tostring(e));return end
local PADCORE=[=====[
local old=rawget(_G,"MQ_PAD")
if old and old.shutdown then pcall(old.shutdown) end
local p=ThePlayer
if not p or not p.HUD then return end
local json=require("json")
local Widget=require("widgets/widget")
local PAD={ver=2,hud=p.HUD,cfg={bind={},btnmap={},hold=.35,calv=2},logver=0}
rawset(_G,"MQ_PAD",PAD)
local function say(s) Networking_SystemMessage("Пульт: "..tostring(s):sub(1,200)) end
PAD.say=say
local GST=rawget(_G,"GetStaticTime")
local function now() if GST then return GST() end return GetTime() end
local FILE="mq_pad_cfg"
local function save()
 local ok,s=pcall(json.encode,PAD.cfg)
 if ok and type(s)=="string" then TheSim:SetPersistentString(FILE,s,false) end
end
PAD.save=save
local BT={"LT","RT","LB","RB","LS","RS","SELECT","START","Y","X","B","A","DPAD_UP","DPAD_DOWN","DPAD_LEFT","DPAD_RIGHT"}
PAD.BT=BT
local DEFN={
 DPAD_UP={"CONTROL_PRESET_DPAD_UP","CONTROL_FOCUS_UP"},
 DPAD_DOWN={"CONTROL_PRESET_DPAD_DOWN","CONTROL_FOCUS_DOWN"},
 DPAD_LEFT={"CONTROL_PRESET_DPAD_LEFT","CONTROL_FOCUS_LEFT"},
 DPAD_RIGHT={"CONTROL_PRESET_DPAD_RIGHT","CONTROL_FOCUS_RIGHT"},
 LB={"CONTROL_ROTATE_LEFT","CONTROL_SCROLLBACK"},
 RB={"CONTROL_ROTATE_RIGHT","CONTROL_SCROLLFWD"},
 Y={"CONTROL_INVENTORY_EXAMINE"},
}
PAD.NAME={DPAD_UP="Вверх",DPAD_DOWN="Вниз",DPAD_LEFT="Влево",DPAD_RIGHT="Вправо",SELECT="Select",START="Menu"}
local codemap,names,RAW,tapcodes={}, {}, {}, {}
local view,ctlstate,bcount,down={}, {}, {}, {}
local sess,capture
local LOG={}
PAD.log=LOG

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
 for _,id in ipairs(BT) do
  local m=PAD.cfg.btnmap[id]
  if type(m)=="table" then
   for _,c in ipairs(m) do if not istap(c) then codemap[c]=id end end
  end
 end
 for _,id in ipairs(BT) do
  local m=PAD.cfg.btnmap[id]
  if not (type(m)=="table" and #m>0) then
   for _,n in ipairs(DEFN[id] or {}) do
    local c=rawget(_G,n)
    if type(c)=="number" and not codemap[c] and not istap(c) then codemap[c]=id end
   end
  end
 end
end
local NOISE={CONTROL_INVENTORY_UP=1,CONTROL_INVENTORY_DOWN=1,CONTROL_INVENTORY_LEFT=1,CONTROL_INVENTORY_RIGHT=1,CONTROL_PRIMARY=1,CONTROL_SECONDARY=1}
local function isnoise(c)
 local t=names[c]
 if not t then return false end
 for _,n in ipairs(t) do
  if not (NOISE[n] or n:find("STICK") or n:find("^CONTROL_MOVE_")) then return false end
 end
 return true
end
local function addlog(c,d,b)
 local t=names[c]
 local s
 if t then
  local u={}
  for i=1,math.min(2,#t) do u[#u+1]=(t[i]:gsub("^CONTROL_","")) end
  s=table.concat(u,"/")
 else s="#"..tostring(c) end
 table.insert(LOG,1,{d=d,b=b,s=s})
 while #LOG>9 do table.remove(LOG) end
 PAD.logver=PAD.logver+1
end
local function rebuild()
 local rt={}
 for num,b in pairs(PAD.cfg.bind) do
  if type(b)=="table" and type(b.keys)=="table" and #b.keys>0 then
   rt[#rt+1]={num=num,keys=b.keys,mode=b.mode or "click",plus=b.plus and true or false,prio=(b.plus and 0 or 100)+#b.keys}
  end
 end
 PAD.rt=rt
end
PAD.rt={}

function PAD.trigger(num)
 local b=PAD.cfg.bind[num]
 local run=rawget(_G,"MQ_PAD_RUNNER")
 if run then
  local ok,res,err=pcall(run,num)
  if not ok then say(tostring(res)) elseif res==false then say(tostring(err)) end
  return
 end
 local key=b and b.key
 local live,apply=rawget(_G,"MQ4_IS_ON"),rawget(_G,"MQ4_APPLY_NOW")
 if key and live and apply then
  local ok,e=pcall(apply,key,not live(key))
  if not ok then say(tostring(e)) end
 else
  say("открой меню QoL один раз за сессию, тогда кнопка заработает")
 end
end

local function dn() local n=0 for _ in pairs(down) do n=n+1 end return n end
local function match(x)
 for _,k in ipairs(x.keys) do if not down[k] then return false end end
 local n=dn()
 if x.plus then return n>#x.keys end
 return n==#x.keys
end
local function best(mode)
 local r
 for _,x in ipairs(PAD.rt) do
  if x.mode==mode and match(x) and (not r or x.prio>r.prio) then r=x end
 end
 return r
end
local function active()
 local pl=ThePlayer
 return (not capture) and pl and pl.HUD and pl.HUD==PAD.hud and TheFrontEnd:GetActiveScreen()==pl.HUD
end
local E={}
function E.down()
 sess=sess or {}
 sess.grow=now() sess.consumed=false sess.upseen=false
 local x=best("press")
 if x then sess.consumed=true PAD.trigger(x.num) end
end
function E.up()
 if not sess then return end
 if sess.upseen then return end
 sess.upseen=true
 if sess.consumed then return end
 local x=best("click")
 if x and now()-sess.grow<(PAD.cfg.hold or .35) then sess.consumed=true PAD.trigger(x.num) end
end
local function startCapture(kind,cb)
 if capture then local o=capture capture=nil pcall(o.cb,o,false) end
 capture={kind=kind,cb=cb,t0=now(),keys={},seen={},codes={},cs={},counted={},held=0}
end
local function capCancel()
 local cp=capture
 if cp then capture=nil pcall(cp.cb,cp,false) end
end
function E.tick()
 if capture and now()-capture.t0>15 and capture.held==0 then capCancel() end
 if not PAD.ready or not sess or sess.consumed or not sess.grow then return end
 if not active() then return end
 local x=best("hold")
 if x and now()-sess.grow>=(PAD.cfg.hold or .35) then sess.consumed=true PAD.trigger(x.num) end
end
local function btnChange(b,isdown)
 local act=active()
 if isdown then
  down[b]=now()
  if act then E.down() end
 else
  if act then E.up() end
  down[b]=nil
 end
 if next(down)==nil then sess=nil end
end
local function capHandle(c,d)
 local cp=capture
 if d then
  if isnoise(c) then return false end
  if cp.kind=="bind" then
   local b=codemap[c]
   if not b then
    if not cp.warned then cp.warned=true say("кнопка не распознана — откалибруй на вкладке «Геймпад»") end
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
  if cp.held<=0 then capture=nil pcall(cp.cb,cp,true) end
  return true
 end
 return false
end
local function feed(c,d)
 if PAD.dead or rawget(_G,"MQ_PAD")~=PAD then return end
 if not ThePlayer or ThePlayer.HUD~=PAD.hud then return end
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
 if not b or not PAD.ready then return end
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
PAD.feed=feed

function PAD.learnTap()
 local t=now()
 local safe={}
 for _,list in pairs(DEFN) do
  for _,n in ipairs(list) do local c=rawget(_G,n) if type(c)=="number" then safe[c]=true end end
 end
 local changed=false
 for _,e in ipairs(RAW) do
  if t-e.t<=.6 and not safe[e.c] and not tapcodes[e.c] then tapcodes[e.c]=true changed=true end
 end
 if changed then
  for id,m in pairs(PAD.cfg.btnmap) do
   if type(m)=="table" then
    local nl={}
    for _,c in ipairs(m) do if not tapcodes[c] then nl[#nl+1]=c end end
    if #nl>0 then PAD.cfg.btnmap[id]=nl else PAD.cfg.btnmap[id]=nil end
   end
  end
  buildMap()
  save()
 end
end

function PAD.captureBind(cb) startCapture("bind",function(cp,ok) cb(cp.keys,ok) end) end
function PAD.captureCal(cb) startCapture("cal",function(cp,ok) cb(cp.codes,ok) end) end
function PAD.cancel() capCancel() end
function PAD.capturing() return capture~=nil end
function PAD.mapped(c) return codemap[c]~=nil end
function PAD.pressed(id) return (view[id] or 0)>0 end
function PAD.setMap(id,codes)
 for bid,m in pairs(PAD.cfg.btnmap) do
  if bid~=id and type(m)=="table" then
   local nl={}
   for _,c in ipairs(m) do
    local keep=true
    for _,c2 in ipairs(codes) do if c==c2 then keep=false end end
    if keep then nl[#nl+1]=c end
   end
   if #nl>0 then PAD.cfg.btnmap[bid]=nl else PAD.cfg.btnmap[bid]=nil end
  end
 end
 PAD.cfg.btnmap[id]=codes
 buildMap() save()
end
function PAD.resetMap() PAD.cfg.btnmap={} buildMap() save() end
function PAD.get(num) return PAD.cfg.bind[num] end
function PAD.set(num,b)
 PAD.cfg.bind[num]={keys=b.keys,mode=b.mode or "click",plus=b.plus and true or false,name=b.name,key=b.key}
 save() rebuild()
end
function PAD.clear(num) PAD.cfg.bind[num]=nil save() rebuild() end
function PAD.assigned()
 local L={}
 for num,b in pairs(PAD.cfg.bind) do
  if type(b)=="table" and type(b.keys)=="table" and #b.keys>0 then L[#L+1]={num=num,b=b} end
 end
 table.sort(L,function(a,b) return tostring(a.b.name or a.num)<tostring(b.b.name or b.num) end)
 return L
end
function PAD.count() return #PAD.assigned() end
function PAD.bindtext(b)
 if not b or type(b.keys)~="table" or #b.keys==0 then return "не назначено" end
 local t={}
 for _,k in ipairs(b.keys) do t[#t+1]=PAD.NAME[k] or k end
 local s=table.concat(t," + ")
 if b.plus then s=s.." + любая" end
 return s
end

local tk=p.HUD:AddChild(Widget("MQPadTick"))
tk.OnUpdate=function()
 local ok,e=pcall(E.tick)
 if not ok and not PAD.terr then PAD.terr=true say("таймер: "..tostring(e)) end
end
tk:StartUpdating()
function PAD.shutdown()
 PAD.dead=true
 if tk and tk.inst and tk.inst:IsValid() then tk:Kill() end
end

buildNames() buildMap() rebuild()
TheInput:AddGeneralControlHandler(function(c,d)
 local ok,e=pcall(feed,c,d)
 if not ok and not PAD.ferr then PAD.ferr=true say("ввод: "..tostring(e)) end
end)
TheSim:GetPersistentString(FILE,function(ok,s)
 if PAD.dead then return end
 if ok and type(s)=="string" then
  local ok2,t=pcall(json.decode,s)
  if ok2 and type(t)=="table" then
   if t.calv~=2 then t.btnmap={} t.calv=2 end
   for k,v in pairs(t) do PAD.cfg[k]=v end
   if type(PAD.cfg.bind)~="table" then PAD.cfg.bind={} end
   if type(PAD.cfg.btnmap)~="table" then PAD.cfg.btnmap={} end
  end
 end
 buildMap() rebuild()
 PAD.ready=true
end)
]=====]
local function installMenuButton(p)
 if not p or not p.HUD then return end
 do local pf,pe=loadstring(PADCORE);if pf then local pok,perr=pcall(pf);if not pok then Networking_SystemMessage("Пульт: "..tostring(perr)) end else Networking_SystemMessage("Пульт: "..tostring(pe)) end end
 if p._mq4menuroot and p._mq4menuroot.inst and p._mq4menuroot.inst:IsValid() then p._mq4menuroot:Kill() end
 local W=require("widgets/widget");local B=require("widgets/imagebutton");local T=require("widgets/text")
 local root=p.HUD:AddChild(W("QoLMenuAnchor"));root:SetHAnchor(ANCHOR_RIGHT);root:SetVAnchor(ANCHOR_TOP);root:SetPosition(0,0,0);p._mq4menuroot=root
 local w=root:AddChild(W("QoLMenuButton"));w:SetPosition(-85,-85,0);w.MW_bs=.90;w:SetScale(.90,.90,.90);w._mq4present=true;p._mq4menu=w
 local b=w:AddChild(B("images/global.xml","square.tex","square.tex","square.tex"));b.scale_on_focus=false;b.move_on_click=false
 if b.ForceImageSize then b:ForceImageSize(108,54) else b.size_x=108;b.size_y=54;b.image:ScaleToSize(108,54) end
 if b.SetFocusScale then b:SetFocusScale(1,1,1) end
 if b.ForceImageSize then b:ForceImageSize(108,54) else b.image:ScaleToSize(108,54) end
 b.image:SetTint(.18,.27,.28,.93)
 local t=b:AddChild(T(CHATFONT or UIFONT or NUMBERFONT,30,""));t:SetColour(1,.90,.96,1);t:SetClickable(false);local iset=function() end;do local ib=rawget(_G,"MQ4_ICON_BIND");if ib then local okb,sf=pcall(ib,b,"gears",0,0,42);if okb and type(sf)=="function" then iset=sf end end end
 local sub=b:AddChild(T(CHATFONT or UIFONT or NUMBERFONT,18,""));sub:SetPosition(0,0,0);sub:SetClickable(false);sub:SetColour(.82,.93,.84,1);sub:Hide()
 local last
 root.inst:DoPeriodicTask(.5,function()
  if ThePlayer~=p or p._mq4menu~=w or not w.inst:IsValid() then return end
  local f=rawget(_G,"MQ44_OWNER");local k=f and f(p);local label=(rawget(_G,"MQ44_LABELS") or {})[k or ""]
  local text=p._mqpause and "ПАУЗА" or label or ""
  if last==text then return end;last=text
  if text=="" then iset("gears");t:SetPosition(0,0,0);sub:Hide();b.image:SetTint(.18,.27,.28,.93)
  else iset(nil);t:SetPosition(0,0,0);sub:SetString(text);sub:Show();b.image:SetTint(p._mqpause and .48 or .22,p._mqpause and .30 or .38,p._mqpause and .22 or .29,.92) end
 end,0)
 b:SetOnClick(function()
  local PP=rawget(_G,"MQ_PAD");if PP and PP.learnTap then pcall(PP.learnTap) end;local open=rawget(_G,"MQ4_OPEN_MENU");if open then open() else Networking_SystemMessage("QoL: меню ещё загружается") end
 end)
 local restore=rawget(_G,"MQ4_HUD_RESTORE");if restore then restore(p,"_mq4menu",w);return end
 TheSim:GetPersistentString("mw_bp_pos",function(ok,data)
  if not ok or not data or p._mq4menu~=w or not w.inst:IsValid() then return end
  for l in data:gmatch("[^\n]+") do local n,x,y=l:match("^([^=]+)=([%-%d%.]+),([%-%d%.]+)$");if n=="_mq4menu" and tonumber(x) and tonumber(y) then w:SetPosition(tonumber(x),tonumber(y),0);break end end
 end)
 TheSim:GetPersistentString("mw_bp_mult",function(ok,data)
  if not ok or not data or p._mq4menu~=w or not w.inst:IsValid() then return end
  for l in data:gmatch("[^\n]+") do local n,v=l:match("^([^=]+)=([%d%.]+)$");if n=="_mq4menu" and tonumber(v) then local m=math.max(.35,math.min(2.5,tonumber(v)));w.MW_mult=m;w:SetScale(w.MW_bs*m,w.MW_bs*m,w.MW_bs*m);break end end
 end)
end
local knownFeatures={speed=true,heal=true,boss=true,mobhp=true,damage=true,buff=true,light=true,fuel=true,localburn=true,fire=true,day=true,gather=true,fishing=true,till=true,farm=true,crop=true,cook=true,smartpot=true,food=true,book=true,kitchen=true,beef=true,ride=true,mountstats=true,store=true}
rawset(_G,"MQ195_KNOWN",function(k) return knownFeatures[k]==true end)
local function retiredMacro(line)
 if type(line)~="string" or not line:find('mq4_pack',1,true) then return false end
 local k=line:match('assert%(loadstring%(s%)%)%(%)%("([%w_]+)",true%)') or line:match('assert%(loadstring%(s%)%)%(%)%("([%w_]+)",false%)')
 return k~=nil and not knownFeatures[k]
end
local function legacyLine(line)
 if type(line)~='string' then return false end
 local markers={'P._hd','P._mb','P._md','P._mk','MW_BX','function MW_Fade','p._hr:Cancel()','p._mhp:Cancel()','p._mdt:Cancel()','C.hpb','H.MWH.mhp','H.MWH.mdm','H.MWH.mbk'}
 for _,m in ipairs(markers) do if line:find(m,1,true) then return true end end
 return false
end
rawset(_G,'MQ190_LEGACY_LINE',legacyLine)
local function silentExternal(line)
 line=line:gsub('TheNet%s*:%s*Announce%s*%(', 'print(')
 line=line:gsub('c_announce%s*%(', 'print(')
 return line
end
rawset(_G,'MQ190_SILENT_EXTERNAL',silentExternal)
local stopLegacy=[==[
local function stop(q)
 if not q then return end
 for _,key in ipairs({'_hr','_mhp','_mdt','_bossTask','_bs','_mq5food','_mq5buff','_mq5fire','_mq5ride'}) do
  if q[key] then pcall(function() q[key]:Cancel() end);q[key]=nil end
 end
 if q._mq5damage then pcall(function() q:RemoveEventCallback('onhitother',q._mq5damage) end);q._mq5damage=nil end
end
]==]
local function silenceLegacy(p)
 assert(loadstring(stopLegacy..'stop(ThePlayer)'))()
 local uid=p.userid
 if (type(uid)~="string" or uid=="") and TheNet.GetUserID then local ok,v=pcall(TheNet.GetUserID,TheNet);if ok then uid=v end end
 local admin=false;if TheNet.GetIsServerAdmin then local ok,v=pcall(TheNet.GetIsServerAdmin,TheNet);admin=ok and v==true end
 if not TheWorld.ismastersim and admin and type(uid)=='string' and uid~='' and TheNet.SendRemoteExecute then
  local x,y,z=p.Transform:GetWorldPosition()
  local body=stopLegacy..'for _,q in ipairs(AllPlayers or {}) do if q.userid=='..string.format('%q',uid)..' then stop(q);break end end'
  local ok,e=pcall(TheNet.SendRemoteExecute,TheNet,body,x,z)
  if not ok then Networking_SystemMessage('QoL: не удалось остановить старые серверные задачи: '..tostring(e)) end
 end
 local controls=p.HUD and p.HUD.controls
 if controls and controls.hpb then pcall(function() controls.hpb:Kill() end);controls.hpb=nil end
 for _,key in ipairs({'_mb','_md','_mk'}) do if p[key] then pcall(function() p[key]:Kill() end);p[key]=nil end end
 if ChatHistory and ChatHistory.MWH then for _,key in ipairs({'hpb','mhp','mdm','mbk'}) do ChatHistory.MWH[key]=nil end end
 p._hd=nil
end
local function migrateLegacyMacros(p,done,guard)
 local function current() return ThePlayer==p and p:IsValid() and (not guard or guard()) end
 local keys={'mw_macro','mw_macro_off','mw_macro_sv'}
 local function step(i)
  if not current() then return end
  if i>#keys then local ok,e=pcall(done);if not ok then Networking_SystemMessage("QoL запуск: "..tostring(e)) end;return end
  TheSim:GetPersistentString(keys[i],function(ok,data)
   if not current() then return end
   if not ok or type(data)~='string' then step(i+1);return end
   local lines={};local changed=false;local wasHP=false;local wasMount=false
   for line in data:gmatch('[^\n]+') do
    if retiredMacro(line) then changed=true
    elseif legacyLine(line) then changed=true;if line:find('P._hd',1,true) or line:find('p._hr:Cancel()',1,true) or line:find('C.hpb',1,true) then wasHP=true else wasMount=true end
    else
     local revised=line
     if line:find('P._mwMermHook',1,true) and line:find('Merm silence active:',1,true) then revised=silentExternal(line) end
     if revised~=line then changed=true end;lines[#lines+1]=revised
    end
   end
   if wasHP and i<3 and not data:find('assert(loadstring(s))()("mobhp",true)',1,true) then
    lines[#lines+1]='LTheSim:GetPersistentString("mq4_pack",function(o,s) local a,e=pcall(function() assert(o and s,"Install QoL first");assert(loadstring(s))()("mobhp",true) end);if not a then Networking_SystemMessage(tostring(e)) end end) --M'
   end
   if wasMount and i<3 and not data:find('assert(loadstring(s))()("mountstats",true)',1,true) then
    lines[#lines+1]='LTheSim:GetPersistentString("mq4_pack",function(o,s) local a,e=pcall(function() assert(o and s,"Install QoL first");assert(loadstring(s))()("mountstats",true) end);if not a then Networking_SystemMessage(tostring(e)) end end) --M'
   end
   if changed then TheSim:SetPersistentString(keys[i],table.concat(lines,'\n'),false,function(written) if not current() then return end;if written==false then Networking_SystemMessage("QoL: не удалось очистить "..keys[i]);step(i+1);return end;step(i+1) end) else step(i+1) end
  end)
 end
 step(1)
end
local function launch()
 local p=ThePlayer
 local hadMob=p._mq190hadMob or (p.HUD.controls and p.HUD.controls.hpb~=nil) or p._mq4mobhp~=nil;p._mq190hadMob=nil
 local presentation_ok,presentation_error=pcall(installPresentation,p)
 if not presentation_ok then Networking_SystemMessage("QoL visual setup: "..tostring(presentation_error)) end
 if p._mq47profile and p._mq47profile.stop then pcall(p._mq47profile.stop) end;p._mq47profile=nil
 if p._mq45opacity and p._mq45opacity.task then p._mq45opacity.task:Cancel() end;p._mq45opacity=nil
 p._mq4requests={}
 rawset(_G,"MQ4_MENU_PENDING",nil)
 rawset(_G,"MW_BP_OPENING",false)
 -- Rebuild enabled visual controls from the new modules. Active batches are deliberately not resumed.
 local rebuild={};local disabled={};if hadMob then rebuild[#rebuild+1]="mobhp" end
 if p._mq190hadMount or p._mq4mountstats then rebuild[#rebuild+1]="mountstats" end;p._mq190hadMount=nil
 for k,v in pairs(p._mq178r or {}) do disabled[k]=not v.active end
 for k,slot in pairs({beef="_mq4beef2",cook="_mq4cook2",fire="_mq4fire",ride="_mq4ride",buff="_mq4buff",localburn="_mq4locallocalburn",day="_mq4localday",till="_mq4farmtill",farm="_mq4farmfarm",crop="_mq4farmcrop",smartpot="_mq4farmsmartpot",book="_mq4farmbook",speed="_mq4auto_speed",fishing="_mq4auto_fishing",heal="_mq4auto_heal",kitchen="_mq4kitchen",store="_mq4store",boss="_bHUD"}) do
  local w=p[slot];if w and w.inst and w.inst:IsValid() then rebuild[#rebuild+1]=k end
 end
 if p._mq4 and p._mq4.damageanim then rebuild[#rebuild+1]="damage" end
 if p._mq4 and p._mq4.foodvalues then rebuild[#rebuild+1]="food" end
 table.sort(rebuild)
 p._mqkitchenreq=(p._mqkitchenreq or 0)+1
 local kitchen=p._mqkitchen
 if kitchen then kitchen.active=false;kitchen.options=false;if kitchen.task then kitchen.task:Cancel() end;if kitchen.contextTask then kitchen.contextTask:Cancel() end;for _,w in pairs({kitchen.root,kitchen.panel,kitchen.guidePanel}) do if w and w.inst and w.inst:IsValid() then w:Kill() end end end
 p._mqkitchen=nil;p._mq4kitchen=nil;p._mq4kitchenpanel=nil;p._mq4recipeguide=nil
 if p._mqstore and p._mqstore.close then pcall(p._mqstore.close) end;p._mqstore=nil;p._mq4store=nil
 local restorelight=p._mq4 and p._mq4.lighttask~=nil
 local restorefuel=p._mq4 and p._mq4.fueltask~=nil
 local restoregather=p._mq6 and p._mq6.gathertask~=nil
 -- Stop retired features already running in this world, without touching live retained tasks.
 local function clean(q,k,slot)
  if not q then return end
  if q[k.."task"] then q[k.."task"]:Cancel();q[k.."task"]=nil end
  for _,suffix in ipairs({"root","overlay"}) do
   local w=q[k..suffix];if w and w.inst and w.inst:IsValid() then w:Kill() end
   q[k..suffix]=nil
  end
  p[slot]=nil
 end
 if p then
  for _,k in ipairs({"range","armor","rarity","gather"}) do clean(p._mq6,k,"_mq4local"..k) end
  if p._mq4 then for _,key in ipairs({"lighttask","fueltask"}) do if p._mq4[key] then p._mq4[key]:Cancel();p._mq4[key]=nil end end end
  local q=p._mq6
  if q and q.raritymarks then
   for _,w in pairs(q.raritymarks) do if w and w.inst and w.inst:IsValid() then w:Kill() end end
   q.raritymarks=nil
  end
  clean(p._mq7,"memory","_mq4farmmemory")
  -- Replace old running gardening closures only on explicit reload.
  for _,k in ipairs({"till","farm","crop"}) do clean(p._mq7,k,"_mq4farm"..k) end
  if p._mq7 then
   p._mq7.memoryenabled=false;p._mq7.tilling=false;p._mq7.farmmode=0
   p._mq7.smartplan=nil;p._mq7.preview=nil;p._mq7.farmoptions=false;p._mq7.smartidle=nil;p._mq7.farmWait=nil
  end
 end
 if p and p._mqabi_retreat then
  local v=p._mqabi_retreat;v.active=false
  if v.task then v.task:Cancel() end
  if v.root and v.root.inst and v.root.inst:IsValid() then v.root:Kill() end
  p._mqabi_retreat=nil;p._mq4auto_abigail=nil
 end
 if p and p._mq178r then
  for k,v in pairs(p._mq178r) do
   v.active=false;if v.unhook then local yes,why=pcall(v.unhook);if not yes then Networking_SystemMessage("QoL cleanup: "..tostring(why)) end end
   if v.task then v.task:Cancel() end
   if v.root and v.root.inst and v.root.inst:IsValid() then v.root:Kill() end
   p["_mq4auto_"..k]=nil
  end
  p._mq178r=nil
 end
 if p and p._mq178_requests then for k,v in pairs(p._mq178_requests) do p._mq178_requests[k]=v+1 end end
 Networking_SystemMessage("QoL R49 Touch V2 Native R2 Menu Fix")
 do
   if ThePlayer~=p or not p:IsValid() then return end
  local ok,err=pcall(function()
   local apply=f()
    local pending={}
    rawset(_G,"MQ4_OPEN_MENU",function()
     if ThePlayer~=p or not p:IsValid() or not p.HUD then return end
     if rawget(_G,"MQ4_BOOT_TOKEN") then Networking_SystemMessage("QoL: установка ещё не завершена");return end
     if TheFrontEnd:GetActiveScreen()~=p.HUD then Networking_SystemMessage("QoL: закрой консоль или другое окно");return end
     local ok,e=pcall(apply,"menu");if not ok then Networking_SystemMessage("QoL меню: "..tostring(e));local fallback=rawget(_G,"MQ4_MENU_FALLBACK");if fallback then pcall(fallback) end end
    end)
    installMenuButton(ThePlayer)
    local cache=assert(rawget(_G,"MQ4_MODULE_CACHE"),"Нет кэша модулей");local prior=rawget(_G,"MQ192_BRIDGE");if prior and prior.close then pcall(prior.close) end;local bridge={state="idle",owner=p};rawset(_G,"MQ192_BRIDGE",bridge)
    local coop=assert(loadstring(assert(cache.mq197_client,"Нет клиента совместной игры")))()
    local connected,value=pcall(coop,p,bridge,assert(cache.mq197_server,"Нет сервера совместной игры"))
    if connected and value then bridge=value else
     bridge.state="unsupported";bridge.ready=function() return false end;bridge.can=function() return false end;bridge.probe=function() end
     local log=rawget(_G,"MQ193_LOG");if log then log("Связь",tostring(value)) end
    end
    rawset(_G,"MQ192_PROBE",function() if bridge.probe then bridge.probe() else Networking_SystemMessage("QoL: прямой доступ к серверу") end end)
    rawset(_G,"MQ4_AVAILABLE",function(k)
     local b=rawget(_G,"MQ192_BRIDGE");return not ({boss=true,mobhp=true,beef=true,damage=true,buff=true,fire=true,ride=true,mountstats=true})[k] or (TheWorld and TheWorld.ismastersim==true) or (b and b.can and b.can(k))
    end)
    rawset(_G,"MQ4_APPLY_NOW",function(k,on)
     if not knownFeatures[k] then return false,"Устаревший модуль: "..tostring(k) end
     if not ThePlayer or not ThePlayer:IsValid() or not ThePlayer.HUD then error("Войди в мир и установи QoL") end
     pending[k]=nil
     local ok,e=pcall(apply,k,on)
     if not ok then if on then pcall(apply,k,false) end;error(e) end
     return true
    end)
    rawset(_G,"MQ196_PENDING",function(k) return pending[k]==true end)
    rawset(_G,"MQ4_MENU_FALLBACK",function()
     if ThePlayer~=p or not p:IsValid() or TheFrontEnd:GetActiveScreen()~=p.HUD then return end
     local Popup=require("screens/redux/popupdialog")
     local rows={{"boss","HP босса"},{"mobhp","HP существ"},{"damage","Урон"},{"buff","Эффекты"},{"beef","Бифало"},{"mountstats","Бифало верхом"},{"ride","Езда"},{"fire","Горение"},{"food","Еда"},{"light","Автосвет"},{"fuel","Заправка"},{"localburn","Таймер света"},{"day","Сутки"},{"speed","Скорость"},{"heal","Лечение"},{"gather","Автосбор"},{"fishing","Рыбалка"},{"till","Вспашка"},{"farm","Огород"},{"crop","Календарь"},{"cook","Казан"},{"smartpot","Рецепты"},{"book","Варли"},{"kitchen","Кухня"},{"store","Склад"}}
     local function page(i)
      local row=rows[i];local live=rawget(_G,"MQ4_IS_ON");local active=live and live(row[1]);local avail=rawget(_G,"MQ4_AVAILABLE");local allowed=not avail or avail(row[1])
      local function pop() TheFrontEnd:PopScreen() end
      TheFrontEnd:PushScreen(Popup("QoL — резервное меню",row[2].." ("..i.."/"..#rows..")\n"..(allowed and (active and "Включено" or "Выключено") or "Нет серверной связи").."\nИзменения только в текущем сеансе.",{
       {text=active and "Выключить" or "Включить",cb=function() pop();local a=rawget(_G,"MQ4_APPLY_NOW");if a and (active or allowed) then local ok,e=pcall(a,row[1],not active);if not ok then Networking_SystemMessage(tostring(e)) end end;page(i) end},
       {text="Следующая",cb=function() pop();page(i%#rows+1) end},
       {text="Назад",cb=function() pop();page((i-2)%#rows+1) end},
       {text="Закрыть",cb=pop}
      }))
     end
     page(1)
    end)
    rawset(_G,"MQ4_ACTIVITY",function(k)
     local p=ThePlayer;if not p then return nil end
     local a=p._mq178r and p._mq178r[k];local f=p._mq7;local c=p._mq6;local q=p._mq4
     local avail=rawget(_G,"MQ4_AVAILABLE");if avail and not avail(k) then return "Нет приватной связи" end
     if a then if not a.active then return "HUD включён • автоматика выкл." end;return p._mqpause and "На паузе" or "Автоматизация активна" end
     if k=="store" then local v=p._mqstore;return v and v.active and "Сортировка активна" or "Готово к разгрузке" end
     if k=="kitchen" then local v=p._mqkitchen;if v and v.active then return p._mqpause and "На паузе" or "Готовка активна" end;return "Готово к запуску" end
     if k=="farm" then if f and (f.farmmode or 0)>0 then return p._mqpause and "На паузе" or f.smartidle and "Ожидает урожай" or "Автоматизация активна" end;return "Готово к запуску" end
     if k=="till" then return f and f.tilling and (p._mqpause and "На паузе" or "Вспашка активна") or "Готово к запуску" end
     if k=="gather" or k=="fuel" or k=="light" then return p._mqpause and "На паузе" or "Подключено" end
     return nil
    end)
    rawset(_G,"MQ4_IS_ON",function(k)
     local p=ThePlayer;if not p or not p:IsValid() then return false end
     local function valid(w) return w and w.inst and w.inst:IsValid() end
     local q=p._mq4 or {};local farm=p._mq7 or {};local client=p._mq6 or {};local autos=p._mq178r or {}
     if k=="store" then local v=p._mqstore;return not not (v and v.task and valid(v.root)) end
     if k=="kitchen" then local v=p._mqkitchen;return not not (v and (v.contextTask or v.task or valid(v.root))) end
     if k=="speed" or k=="heal" or k=="fishing" then local v=autos[k];return not not (v and (v.task or valid(v.root))) end
     if k=="farm" or k=="crop" or k=="till" or k=="smartpot" or k=="book" then return farm[k.."task"]~=nil end
     if k=="gather" or k=="day" or k=="localburn" then return client[k.."task"]~=nil end
     if k=="food" then return q.foodvalues~=nil end
     if k=="damage" then return q.damageanim~=nil end
     if k=="boss" then return q.anim~=nil and q.boss~=nil end
     if k=="mobhp" then return q.mobhptask~=nil and q.mobhp~=nil end
     if k=="mountstats" then return q.mountstatstask~=nil and q.mountstats~=nil end
     if k=="beef" then return q.beefvis~=nil end
     if k=="buff" or k=="ride" or k=="fire" then return q[k.."vis"]~=nil end
     return q[k.."task"]~=nil
    end)
   local function diagbody()
     local br=rawget(_G,"MQ192_BRIDGE");local states={["local"]="Прямой доступ",ready="Адресная связь работает",checking="Проверяется связь",failed="Нет ответа сервера",unsupported="RPC отсутствует",idle="Не проверено"}
     local live=rawget(_G,"MQ4_IS_ON");if not live then return "Нет данных" end
     local groups={
      {{"speed","Оружие"},{"heal","Лечение"},{"boss","Босс"},{"mobhp","HP существ"},{"damage","Урон"},{"buff","Эффекты"}},
      {{"light","Свет"},{"fuel","Топливо"},{"localburn","Запас света"},{"fire","Горение"},{"day","День"}},
      {{"gather","Сбор"},{"fishing","Рыбалка"},{"till","Вспашка"},{"farm","Посадка"},{"crop","Схемы"}},
      {{"cook","Казан"},{"smartpot","Подбор"},{"food","Еда"},{"book","Книга"},{"kitchen","Кухня"}},
      {{"beef","Бифало"},{"ride","Езда"},{"mountstats","Седло"},{"store","Склад"}}
     }
     local lines={br and states[br.state] or "Нет связи"}
     local own=rawget(_G,"MQ44_OWNER");local current=own and own(ThePlayer);local label=(rawget(_G,"MQ44_LABELS") or {})[current or ""]
     lines[#lines+1]="Диспетчер: "..(ThePlayer._mqpause and "общая пауза" or label or "свободно")
     local count=0;for _ in pairs(rawget(_G,"MW_BP_ALPHA") or {}) do count=count+1 end;lines[#lines+1]="HUD: "..count.." настроек прозрачности"
     local profile=rawget(_G,"MQ47_HUD_STATUS");if profile then local n,b,h,ready=profile();lines[#lines+1]="Вид: "..tostring(n)..(b and " • бой" or "").." • скрыто: "..tostring(h)..(ready and "" or " • загрузка") end
     for _,group in ipairs(groups) do local parts={};for _,v in ipairs(group) do parts[#parts+1]=v[2]..(live(v[1]) and " +" or " −") end;lines[#lines+1]=table.concat(parts,"   ") end
     local q=ThePlayer and ThePlayer._mq7;local logs=rawget(_G,"MQ193_NOTICES") or {}
     if q and q.lastStatus then lines[#lines+1]="Огород: "..q.lastStatus end
     for i=math.max(1,#logs-1),#logs do if logs[i] then lines[#lines+1]=logs[i] end end
     return table.concat(lines,"\n")
   end
   rawset(_G,"MQ193_DIAG",function()
     local body=diagbody()
     local ok,Popup=pcall(require,"screens/redux/popupdialog")
     if ok and Popup then
      local shown,err=pcall(function() TheFrontEnd:PushScreen(Popup("QoL • R49",body,{{text="Закрыть",cb=function() TheFrontEnd:PopScreen() end}})) end)
      if not shown then print(body);print(err) end
     else print(body) end
   end)
   rawset(_G,"MQ196_DIAG",rawget(_G,"MQ193_DIAG"));rawset(_G,"MQ197_DIAG",rawget(_G,"MQ193_DIAG"));rawset(_G,"MQ198_DIAG",rawget(_G,"MQ193_DIAG"));rawset(_G,"MQ199_DIAG",rawget(_G,"MQ193_DIAG"));rawset(_G,"MQ200_DIAG",rawget(_G,"MQ193_DIAG"));rawset(_G,"MQ201_DIAG",rawget(_G,"MQ193_DIAG"));rawset(_G,"MQ202_DIAG",rawget(_G,"MQ193_DIAG"))
   rawset(_G,"MQ44_STATUS",function() local p=ThePlayer;local f=rawget(_G,"MQ44_OWNER");local k=f and f(p);local label=(rawget(_G,"MQ44_LABELS") or {})[k or ""];Networking_SystemMessage("QoL R49: "..(p and p._mqpause and "пауза" or label or "диспетчер свободен")) end)
   rawset(_G,"MQ44_PAUSE",function(on) local p=ThePlayer;if not p or not p:IsValid() then return end;if on==nil then p._mqpause=not p._mqpause else p._mqpause=not not on end;local f=rawget(_G,"MQ44_STATUS");if f then f() end end)
   rawset(_G,"MQ202_EDIT",function(key)
    local player=ThePlayer
    if not player or not player.HUD or rawget(_G,"MW_BP_SCREEN") or rawget(_G,"MQ4_BOOT_TOKEN") then return end
    local names={store="_mq4store",kitchen="_mq4kitchen",recipes="_mq4recipeguide",batch="_mq4kitchenpanel",farm="_mq4farmfarm",crop="_mq4farmcrop",mount="_mq4mountstats",boss="_bHUD"}
    rawset(_G,"MQ202_EDIT_TARGET",names[key] or key)
    local cache=rawget(_G,"MQ4_MODULE_CACHE");local ok,e=pcall(function() assert(loadstring(assert(cache and cache.mq187_mover)))() end)
    if not ok then rawset(_G,"MQ202_EDIT_TARGET",nil);local log=rawget(_G,"MQ193_LOG");if log then log("Редактор",tostring(e)) end end
   end)
   for _,key in ipairs({"MQ187_DIAG","MQ189_DIAG","MQ190_DIAG","MQ191_DIAG","MQ192_DIAG"}) do rawset(_G,key,function() print(diagbody()) end) end
    if restorelight then apply("light",true) end
   if restorefuel then apply("fuel",true) end
   if restoregather then apply("gather",true) end
   local avail=rawget(_G,"MQ4_AVAILABLE")
   for _,k in ipairs(rebuild) do
    local unavailable=not avail(k);if unavailable then pending[k]=true end
    if knownFeatures[k] then local yes,why=pcall(apply,k,not unavailable,disabled[k]);if not yes then Networking_SystemMessage("QoL HUD "..k..": "..tostring(why)) end end
   end
   bridge.onready=function()
    if ThePlayer~=p or not p:IsValid() then return end
    local live=rawget(_G,"MQ4_IS_ON")
    for _,k in ipairs({"boss","mobhp","beef","damage","buff","fire","ride","mountstats","food"}) do
     if (pending[k] or live(k)) and avail(k) then pending[k]=nil;local yes,why=pcall(rawget(_G,"MQ4_APPLY_NOW"),k,true);if not yes then local log=rawget(_G,"MQ193_LOG");if log then log("Связь",k..": "..tostring(why)) end end end
    end
    local screen=rawget(_G,"MW_CSS_INSTANCE");if screen and screen.inst and screen.inst:IsValid() then pcall(screen.Refresh,screen) end
   end
   bridge.onpermissions=function(old,new)
    if ThePlayer~=p or not p:IsValid() then return end
    local live=rawget(_G,"MQ4_IS_ON")
    for _,k in ipairs({"boss","mobhp","beef","damage","buff","fire","ride","mountstats","food"}) do
     if new[k] and not old[k] and (pending[k] or (k=="food" and live(k))) then
      pending[k]=nil;local yes,why=pcall(rawget(_G,"MQ4_APPLY_NOW"),k,true)
      if not yes then local log=rawget(_G,"MQ193_LOG");if log then log("Совместная игра",k..": "..tostring(why)) end end
     end
    end
   end
   if bridge.probe then pcall(bridge.probe) end
   rawset(_G,"MW_CSS_OPENING",false);rawset(_G,"MQ4_SAFE_OPEN_TICKET",nil)
   local tries=0;local function initialOpen()
    if ThePlayer~=p or not p:IsValid() then return end
    if TheFrontEnd:GetActiveScreen()==p.HUD then local open=rawget(_G,"MQ4_OPEN_MENU");if open then open() end;return end
    tries=tries+1;if tries<20 then p:DoTaskInTime(.5,initialOpen) end
   end;initialOpen()
  end)
  if not ok then Networking_SystemMessage(tostring(err)) end
 end
 
end
-- Stage every module in memory and compile before changing persistent packs.
local bootplayer=ThePlayer
local token={player=bootplayer,progress=GetTime(),phase="download"}
local prior=rawget(_G,"MQ4_BOOT_TOKEN")
if type(prior)=="table" and prior.player==bootplayer and (not prior.progress or GetTime()-prior.progress<65 or prior.phase~="download") then Networking_SystemMessage("QoL: обновление уже запущено");return end
if type(prior)=="table" and prior.watch then prior.watch:Cancel();prior.watch=nil end
rawset(_G,"MQ4_BOOT_TOKEN",token)
local base="https://raw.githubusercontent.com/wellsmoke93-cmd/dst-mobile-qol./"
local modules={
 {"mq200_store","bc069c0a704ef5422aa96b1707689e5089127c16/smart_warehouse_r49.lua"},
 {"mq197_client","6b205c81541c79facc81ce6a5ab10e451d09a43d/coop_client_r49_native_r1.lua"},
 {"mq197_server","455536926fcf9287a8512cfec1953a896b6b2aa7/coop_server_r49_native_r1.lua"},
 {"mq187_client","8f0db6d1fdaa4bc96da5de057b695884616f6407/client_qol_r49.lua"},
 {"mq187_farm","6dbb846c7fb465e79749b44e49c2c97fa4f64587/farm_warly_r45.lua"},
 {"mq187_plant","f6f3f63ca5fec1181f1c77cb5dcc49da361843c8/farm_plant_smart_r45.lua"},
 {"mq187_kitchen","256b94c620198f0aa697b651a634514d6bfaf9c0/smart_kitchen_r45.lua"},
 {"mq187_mover","61dfcb6f29c1080929785398826663e562fbb440/btnplacer_r49_touch_v2.lua"},
  {"mq187_menu","https://raw.githubusercontent.com/jarlini69420-bit/Read-only-Public-Clipboard-/c7607434e83bcad1b2d4f6aade5b5b35ff132fd9/commandscreen.lua"},
 {"mq191_catalog","https://raw.githubusercontent.com/jarlini69420-bit/Read-only-Public-Clipboard-/c7607434e83bcad1b2d4f6aade5b5b35ff132fd9/contents.json"},
}
local function still()
 return rawget(_G,"MQ4_BOOT_TOKEN")==token and ThePlayer==bootplayer and bootplayer and bootplayer:IsValid() and bootplayer.HUD
end
local function abort(msg)
 if token.watch then token.watch:Cancel();token.watch=nil end
 if still() then rawset(_G,"MQ4_BOOT_TOKEN",nil);Networking_SystemMessage("QoL: "..msg) end
end
local function progress(phase) token.progress=GetTime();token.phase=phase;token.warned=nil end
token.watch=bootplayer:DoPeriodicTask(1,function()
 if not still() then if token.watch then token.watch:Cancel();token.watch=nil end;return end
 if GetTime()-token.progress>65 then
  if token.phase=="download" then abort("Обновление зависло при загрузке. Повтори команду.")
  elseif not token.warned then token.warned=true;Networking_SystemMessage("QoL: запись не подтверждена. Не запускай обновление повторно до ответа или перезахода в мир.") end
 end
end)
local staged={}
-- One shared layout read before any widget rebuild; older standalone macros retain their own fallback.
local function loadLayout()
 progress("layout")
 local function install(pos,sc,alpha)
  progress("pack")
  if not still() then return end
  rawset(_G,"MW_BP_POS",pos);rawset(_G,"MW_BP_SCALE",sc);rawset(_G,"MW_BP_ALPHA",alpha);rawset(_G,"MQ45_OPACITY_READY",true)
  rawset(_G,"MQ4_HUD_CACHE_READY",true)
  rawset(_G,"MQ4_HUD_RESTORE",function(p,key,w)
   if ThePlayer~=p or p[key]~=w or not w.inst or not w.inst:IsValid() then return end
   local q=w:GetPosition()
   if not w.MW_defaultpos then w.MW_defaultpos={x=q.x,y=q.y} end
   local o=(rawget(_G,"MW_BP_POS") or {})[key]
   local m=(rawget(_G,"MW_BP_SCALE") or {})[key]
   if o and type(o.x)=="number" and type(o.y)=="number" then w:SetPosition(o.x,o.y,0) end
   if type(m)=="number" then
    m=math.max(.35,math.min(2.5,m));w.MW_mult=m
    local base=w.MW_bs or (type(w.normal_scale)=="table" and w.normal_scale[1]) or w:GetScale().x
    w.MW_bs=base;local v=base*m
    if type(w.normal_scale)=="table" then local fr=1;if type(w.focus_scale)=="table" and w.normal_scale[1]~=0 then fr=w.focus_scale[1]/w.normal_scale[1] end;w.normal_scale={v,v,v};if type(w.focus_scale)=="table" then w.focus_scale={v*fr,v*fr,v*fr} end end
    w:SetScale(v,v,v)
   end
   local a=(rawget(_G,"MW_BP_ALPHA") or {})[key];local apply=rawget(_G,"MQ45_OPACITY_APPLY");if a and apply then apply(key,w,a) end
  end)
  TheSim:SetPersistentString("mq4_pack",s,false,function(written)
    if not still() then return end
    if written==false then abort("Не удалось записать основной модуль");return end
    local cache={};for i,m in ipairs(modules) do cache[m[1]]=staged[i] end;rawset(_G,"MQ4_MODULE_CACHE",cache)
    local ok,e=pcall(function()
     bootplayer._mq190hadMob=(bootplayer.HUD.controls and bootplayer.HUD.controls.hpb~=nil) or bootplayer._mq4mobhp~=nil
     bootplayer._mq190hadMount=bootplayer._mb~=nil or bootplayer._md~=nil or bootplayer._mk~=nil or bootplayer._mq4mountstats~=nil
     silenceLegacy(bootplayer);migrateLegacyMacros(bootplayer,function()
      if not still() then return end
      if token.watch then token.watch:Cancel();token.watch=nil end;rawset(_G,"MQ4_BOOT_TOKEN",nil);launch()
     end,still)
    end);if not ok then abort("Ошибка запуска: "..tostring(e)) end
   end)
 end
 local function legacy()
 TheSim:GetPersistentString("mw_bp_pos",function(ok,data)
  if not still() then return end
  local pos={}
  if ok and data then for l in data:gmatch("[^\n]+") do local n,x,y=l:match("^([^=]+)=([%-%d%.]+),([%-%d%.]+)$");x=tonumber(x);y=tonumber(y);if n and x and y then pos[n]={x=x,y=y} end end end
  TheSim:GetPersistentString("mw_bp_mult",function(ok2,data2)
   if not still() then return end
   local sc={}
   if ok2 and data2 then for l in data2:gmatch("[^\n]+") do local n,v=l:match("^([^=]+)=([%d%.]+)$");v=tonumber(v);if n and v then sc[n]=math.max(.35,math.min(2.5,v)) end end end
   TheSim:GetPersistentString("mw_bp_alpha",function(ok3,data3)
    if not still() then return end
    local alpha={};if ok3 and type(data3)=="string" then for l in data3:gmatch("[^\n]+") do local n,v=l:match("^([^=]+)=([%d%.]+)$");v=tonumber(v);if n and v then alpha[n]=math.max(.15,math.min(1,v)) end end end
    install(pos,sc,alpha)
   end)
  end)
 end)
 end
 TheSim:GetPersistentString("mw_bp_layout_r46",function(ok,data)
  if not still() then return end
  local yes,t=pcall(function() return ok and type(data)=="string" and require("json").decode(data) end)
  if not yes or type(t)~="table" or t.version~=1 or type(t.pos)~="table" or type(t.scale)~="table" or type(t.alpha)~="table" then legacy();return end
  local pos,sc,alpha={},{},{}
  local function finite(v) return type(v)=="number" and v==v and math.abs(v)<1000000 end
  for k,v in pairs(t.pos) do if type(k)=="string" and type(v)=="table" and finite(v.x) and finite(v.y) then pos[k]={x=v.x,y=v.y} end end
  for k,v in pairs(t.scale) do if type(k)=="string" and finite(v) then sc[k]=math.max(.35,math.min(2.5,v)) end end
  for k,v in pairs(t.alpha) do if type(k)=="string" and finite(v) then alpha[k]=math.max(.15,math.min(1,v)) end end
  install(pos,sc,alpha)
 end)
end
local function save(i)
 if not still() then return end
 progress("write")
 if i>#modules then loadLayout();return end
 if modules[i][1]=="mq191_catalog" then
  local body=staged[i];local chunk=24000;local n=math.ceil(#body/chunk)
  local function write(k)
   if not still() then return end
   progress("catalog")
   if k>n then
    TheSim:SetPersistentString("mq191_catalog_index",n.."|"..#body,false,function(ok) if ok==false then abort("Ошибка записи списка");return end;save(i+1) end);return
   end
   TheSim:SetPersistentString("mq191_catalog_"..k,body:sub((k-1)*chunk+1,k*chunk),false,function(ok) if ok==false then abort("Ошибка записи списка");return end;write(k+1) end)
  end;write(1);return
 end
 TheSim:SetPersistentString(modules[i][1],staged[i],false,function(ok) if ok==false then abort("Ошибка записи модуля "..modules[i][1]);return end;save(i+1) end)
end
local function fetch(i,attempt)
  if not still() then return end
  progress("download")
  if i>#modules then
   local o,f=bootplayer._mq45opacity,bootplayer._mq47profile
   if installingBusy(bootplayer) or (o and (o.layoutInFlight or o.backupBusy)) or (f and f.saving) then abort("Останови автоматизацию и дождись сохранения HUD, затем повтори обновление");return end
   save(1);return
  end
  attempt=attempt or 1
  local path=modules[i][2];local url=path:match("^https://") and path or base..path
  local settled=false
  local function retry(why)
   if not still() then return end
   if attempt<3 then bootplayer:DoTaskInTime(attempt,function() fetch(i,attempt+1) end)
   else abort("Не удалось скачать "..modules[i][1]..": "..tostring(why)..". Предыдущая версия сохранена.") end
  end
  bootplayer:DoTaskInTime(15,function() if not settled and still() then settled=true;retry("timeout") end end)
  local ok,err=pcall(function() TheSim:QueryServer(url,function(a,b,c)
   if settled or not still() then return end;settled=true
   if not b or type(a)~="string" or #a==0 or (type(c)=="number" and c~=200) then retry(c or "empty response");return end
   if modules[i][1]=="mq191_catalog" then
    local ok,j=pcall(function() return require("json").decode(a) end)
    if not ok or type(j)~="table" or #j<1 then abort("Ошибка списка команд");return end
   else
    local m,e=loadstring(a)
    if not m then abort("Ошибка "..modules[i][1]..": "..tostring(e));return end
   end
   staged[i]=a;fetch(i+1)
  end,"GET") end)
  if not ok and not settled then settled=true;retry(err) end
 end
 fetch(1)
