-- wspolny bot: pan idzie na pole, z ktorego banka siega najblizej szczura; pies biegnie, gdy szczur jest w bance
local L=require("logic")
local B={}
local N={{1,0},{-1,0},{0,1},{0,-1}}
local function tile(e) return math.floor(e.x),math.floor(e.y) end
local function map(g,sx,sy,ok)
 local d,q,h={[sy*L.W+sx]=0},{{sx,sy}},1
 while q[h] do local x,y=q[h][1],q[h][2] h=h+1
  for _,n in ipairs(N) do local a,b=x+n[1],y+n[2] local k=b*L.W+a
   if not d[k] and not L.solid(g,a,b) and ok(a,b) then d[k]=d[y*L.W+x]+1 q[#q+1]={a,b} end end end
 return d end
local function step(e,d)
 local x,y=tile(e) local v=d[y*L.W+x] if not v or v==0 then return x+.5-e.x,y+.5-e.y end
 for _,n in ipairs(N) do if d[(y+n[2])*L.W+x+n[1]]==v-1 then
  local dx,dy=x+n[1]+.5-e.x,y+n[2]+.5-e.y local l=math.sqrt(dx*dx+dy*dy) return dx/l,dy/l end end
 return 0,0 end
-- plan: numery lamp, ktore pan zapala po kolei, zanim zacznie polowac
function B.run(p,lamps,seed,cap,n,plan)
 math.randomseed(seed) local g=L.new(p,math.random,n) local todo={} for _,k in ipairs(lamps and plan or {}) do todo[#todo+1]=k end local dogk,tgt,goal=0,nil,nil local nextplan=0
 while not g.won and not g.lost and g.time<(cap or 240) do
  local notlow=function(a,b) return not L.lowtile(g,a,b) end
  local mx,my=tile(g.man)
  local tl=g.lamps[todo[1]]
  if tl then goal=tl.y*L.W+tl.x
  elseif g.time>=nextplan then nextplan=g.time+4
   local mine=map(g,mx,my,notlow) local best
   for _,r in ipairs(g.rats) do local rd=L.steps(g,math.floor(r.x),math.floor(r.y))
    for k,v in pairs(mine) do local c=v*.3+(rd[k] or 99)+g.rng()*2 if not best or c<best then best=c goal=k end end end end
  local i={mx=0,my=0,dx=0,dy=0,club=true}
  i.mx,i.my=step(g.man,map(g,goal%L.W,math.floor(goal/L.W),notlow))
  local inb=function(a,b) return L.inbubble(g,a,b) end
  local wx,wy=tile(g.dog) local t,bd,fd=nil,nil,map(g,wx,wy,inb)
  for _,r in ipairs(g.rats) do local x,y=tile(r) local d=fd[y*L.W+x] if d and L.inbubble(g,x,y) and (not bd or d<bd) then t,bd=r,d end end
  if t then i.dx,i.dy=step(g.dog,map(g,math.floor(t.x),math.floor(t.y),inb)) if bd==0 then i.dx,i.dy=t.x-g.dog.x,t.y-g.dog.y end else i.recall=true end
  if tl then i.dx,i.dy,i.recall=0,0,true if L.nearlamp(g)==tl then i.lamp=not tl.lit table.remove(todo,1) end
  elseif lamps then local l=L.nearlamp(g)
   if l and not l.lit then if g.oil>0 then i.lamp=true elseif g.rng()<.005 then for _,o in ipairs(g.lamps) do if o.lit then o.lit=false g.oil=g.oil+1 break end end end end end
  L.update(g,1/30,i)
  for _,e in ipairs(g.events) do if e=="bite" then dogk=dogk+1 end end g.events={}
 end
 return g.time,g.caught,#g.rats,g end
return B
