local S=game:GetService("ReplicatedStorage").Shared
local A,G,D=require(S.Atlas),require(S.Ground),require(S.Vaults)
local Config,L=require(S.Config),require(S.Levels)
local U,E=require(script.Parent.Util),require(script.Parent.Enemies)
local Magic,Progress=require(script.Parent.Magic),require(script.Parent.Progress)
local Net,Ach=require(script.Parent.Net),require(script.Parent.Ach)
local V,C,M=Vector3.new,Color3.fromRGB,Enum.Material
local X={runs={}}
local stone=C(57,58,78)
local function near(p,pos,r)
	local root=U.alive(p)
	return root and p:GetAttribute("Playing") and Magic.state[p] and (root.Position-pos).Magnitude<r
end
local function notice(p,text)
	Net.notify(p,text,C(255,209,120),"banner2")
end
local function clean(run)
	for _,e in ipairs(run.foes) do
		if not e.dead then
			e.dead=true
			E.all[e.model]=nil
			e.model:Destroy()
		end
	end
	run.foes={}
	run.team={}
	run.wave=0
end
function X.build(id,folder)
	local v,d=A.vaults[id],D[id]
	local color=A.zones[v.site.zone][5]
	local center=G.at(v.site.pos)
	local level=v.site.realm==1 and A.levelAt(v.site.pos.X,v.site.pos.Z)+3 or L.inBand(v.site.realm,id%2==1 and 0.18 or 0.55)
	local run={foes={},wave=0,ready=0,center=center,level=level}
	X.runs[id]=run
	local function block(pos,w,h,b,col,mat)
		return U.part({Position=pos,Size=V(w,h,b),Parent=folder,Color=col,Material=mat or M.Slate})
	end
	local function tile(x,y,z,w,h,b,col,mat)
		return block(center+V(x,y,z),w,h,b,col,mat)
	end
	-- Four side passages, three entrance positions and two sanctuary gates.
	local plan=(id-1)%4
	local entry=(math.floor((id-1)/4)%3-1)*15
	local exit=id<=12 and -10 or 10
	local function lintel(z,gap)
		for _,k in ipairs({-1,1}) do
			local edge=23*k
			local jamb=gap+k*5
			tile((edge+jamb)/2,8,z,math.abs(edge-jamb),18,1.5,stone)
		end
		tile(gap,13,z,10,6,2,stone)
		tile(gap,10,z,10,0.6,2.2,color,M.Neon)
	end
	lintel(23,entry)
	lintel(4,exit)
	tile(0,8,-23,46,18,2,stone)
	for _,k in ipairs({-1,1}) do
		tile(k*23,8,0,2,18,46,stone)
		local north=k<0 and plan%2==0 or k>0 and plan<2
		tile(k*7.5,7,north and 9.5 or 17.5,1,16,10,stone)
		tile(k*7.5,9,north and 18 or 9,1,1,8,color,M.Neon)
		local x=14+id%5
		local z=-5-(id*3)%12
		tile(k*x,9,z,3,20,3,stone)
		tile(k*x,11,z,3.3,1,3.3,color,M.Neon)
		for j=-1,1,2 do
			local h=18+(id+j*3+k)%8
			tile(k*21,h/2,j*21,4,h,4,C(92,87,101),M.Brick)
			tile(k*21,h,j*21,4,1,4,color,M.Neon)
		end
	end
	tile(0,16,13.5,46,1,19,stone)
	local altar=tile(0,2,-18,6,5,4,color,M.Marble)
	local rules={"Low to high","High to low","Middle, low, high","Middle, high, low","Low, high, middle","High, low, middle"}
	local orders={{1,2,3},{3,2,1},{2,1,3},{2,3,1},{1,3,2},{3,1,2}}
	local rule=(id-1)%6+1
	local order=orders[rule]
	local shuffle=orders[(id*5+math.floor((id-1)/6))%6+1]
	local solved=setmetatable({},{__mode="k"})
	run.runes,run.order,run.traps={},{},{}
	local function sign(part,text)
		local gui=Instance.new("BillboardGui")
		gui.Size=UDim2.fromOffset(160,38)
		gui.StudsOffset=V(0,3,0)
		gui.MaxDistance=32
		gui.Parent=part
		local l=Instance.new("TextLabel")
		l.Size=UDim2.fromScale(1,1)
		l.BackgroundTransparency=1
		l.TextColor3=C(255,233,160)
		l.TextStrokeTransparency=0.2
		l.Font=Enum.Font.GothamBold
		l.TextSize=15
		l.Text=text
		l.Parent=gui
	end
	local clue=tile(entry,7,23,1,1,1,color,M.Neon)
	clue.CanCollide=false
	sign(clue,rules[rule])
	for j=1,3 do
		local rank=shuffle[j]
		local x=(j-2)*15
		local rune=tile(x,2,6.5,2,5,2,color,M.Neon)
		run.runes[rank]=rune
		run.order[j]=order[j]
		local value=id+rank*3
		local mode=math.floor((id-1)/6)
		local label=mode==0 and tostring(value) or mode==1 and ((value-j).." + "..j) or mode==2 and ((value+j).." - "..j) or ((value*2).." / 2")
		sign(rune,label)
		local pr=U.prompt(rune,"Tune "..label,rules[rule],0.25,8)
		pr.Triggered:Connect(function(p)
			if not near(p,rune.Position,10) or not A.open(p,v.site.realm) then return end
			local n=solved[p] or 0
			if n==3 then
				notice(p,"Seal open. Use the altar.")
				return
			end
			if rank~=order[n+1] then
				solved[p]=0
				notice(p,"Reset · "..rules[rule])
				return
			end
			solved[p]=n+1
			rune:SetAttribute("Tone",rank)
			notice(p,n==2 and "Seal open! Awaken the altar." or ("Rune "..(n+1).."/3 · "..rules[rule]))
		end)
		local plate=tile(x,0.35,12+((j+id)%4),plan==0 and 10 or 5,0.35,plan==1 and 8 or 4,stone,M.Neon)
		plate.CanCollide=false
		run.traps[j]=plate
	end
	run.plan=plan
	run.tick=id%5
	local boardPos=G.at(v.town.pos)+V(v.site.realm>1 and id%2==0 and -15 or 15,0,9)
	local board=block(boardPos+V(0,3,0),7,6,1,stone,M.WoodPlanks)
	block(boardPos+V(0,6,0),8,0.6,1.4,color,M.Neon)
	block(boardPos+V(0,3,0.57),4,3,0.15,C(249,216,150),M.Fabric)
	local scout=block(G.at(v.scout.pos)+V(9,2,22),2,5,2,color,M.Neon)
	run.board,run.scout,run.altar=board,scout,altar
	local key="trail"..id
	local drop="relic"..id
	local verbs={"Recover the lost charts","Gather a crystal sample","Trace the missing caravan","Decode the old runes"}
	local action=verbs[1+(id-1)%4]
	local function stage(p) return Magic.state[p].stats[key] or 0 end
	local function pin(p,part,label)
		Net.get("Waypoint"):FireClient(p,part.Position,label)
	end
	local function award(p,n)
		if stage(p)~=n then return end
		Magic.state[p].stats[key]=n+1
		Ach.bump(p,"quests")
		Progress.addGold(p,20+n*8)
		Progress.addXP(p,L.xpFor(level))
		Magic.give(p,"dust",n+1)
	end
	local function prompt(part,label,title,fn)
		local pr=U.prompt(part,label,title,0.55,11)
		pr.Triggered:Connect(function(p)
			if near(p,part.Position,14) and A.open(p,v.site.realm) then fn(p) end
		end)
	end
	prompt(board,"Track expedition",d[1].." · Lv "..level,function(p)
		if stage(p)==0 then Magic.state[p].stats[key]=1 end
		local n=stage(p)
		if n==1 then
			pin(p,scout,v.scout.name)
			notice(p,action.." at "..v.scout.name..".")
		elseif n<4 then
			pin(p,altar,d[1])
			notice(p,n==2 and "Clear both patrols in "..d[1] or "Defeat "..d[3])
		elseif n==4 then
			award(p,4)
			Magic.give(p,"r"..A.school(v.site),1)
			notice(p,v.town.name.." is safe. Expedition complete!")
		else
			pin(p,altar,d[1])
			notice(p,"Replay for a chance at "..d[4]..".")
		end
	end)
	prompt(scout,action,v.scout.name,function(p)
		if stage(p)==0 then
			pin(p,board,v.town.name)
			notice(p,"Take the expedition at "..v.town.name..".")
		else
			award(p,1)
			pin(p,altar,d[1])
			notice(p,"Enter "..d[1].." and awaken the altar.")
		end
	end)
	local function wave(n)
		run.wave=n
		run.foes={}
		local boss=n==3
		local kind=d[4+n]
		local cfg={}
		for k,val in pairs(Config.Enemies[kind]) do cfg[k]=val end
		cfg.name=boss and d[3] or d[2].." "..cfg.name
		cfg.color=color
		cfg.hp=boss and (520+id*9) or math.clamp(cfg.hp,40,115)
		cfg.speed=math.max(10,cfg.speed)+id%3
		cfg.damage=boss and 15 or math.min(9,cfg.damage)
		cfg.scale=boss and 1.35 or 0.95
		cfg.boss=boss
		cfg.abilities={d[8],d[9]}
		local count=boss and 1 or n+1
		local remaining=count
		for i=1,count do
			local pos=center+V((i-(count+1)/2)*9,0,boss and -7 or -5)
			cfg.signature=(id-1)*3+n
			local e=E.spawn(kind,pos,center+V(0,0,-7),boss and cfg or nil,level,cfg)
			table.insert(run.foes,e)
			e.onDefeat=function(dead)
				if run.wave~=n then return end
				remaining=remaining-1
				for p,when in pairs(dead.helpers or {}) do
					if os.clock()-when<=25 and near(p,center,70) then
						run.team[p]=true
						Progress.addXP(p,L.xpFor(level)*(boss and 6 or 1))
						if boss then
							local stats=Magic.state[p].stats
							local pity="pity"..id
							stats[pity]=(stats[pity] or 0)+1
							if stats[pity]>=5 or math.random(1,5)==1 then
								stats[pity]=0
								if not Magic.state[p].inv[drop] then Magic.addPoint(p) end
								Magic.give(p,drop,1)
								notice(p,"Rare find · "..d[4])
							else
								Magic.give(p,"bigpotion",1)
								notice(p,d[4].." guaranteed within "..(5-stats[pity]).." more wins.")
							end
							award(p,3)
							if stage(p)==4 then pin(p,board,"Report to "..v.town.name) end
						end
					end
				end
				if remaining>0 then return end
				if boss then
					run.ready=os.clock()+60
					clean(run)
				else
					if n==2 then
						for p in pairs(run.team) do
							if near(p,center,70) then award(p,2) end
						end
					end
					wave(n+1)
				end
			end
		end
	end
	prompt(altar,"Awaken vault",d[1].." · Lv "..level,function(p)
		if run.wave>0 then
			notice(p,d[1].." · Wave "..run.wave.."/3")
			return
		end
		if os.clock()<run.ready then
			notice(p,"Restoring · "..math.ceil(run.ready-os.clock()).."s")
			return
		end
		if solved[p]~=3 then
			notice(p,"Tune the three entrance runes · "..rules[rule])
			return
		end
		solved[p]=0
		run.team={}
		run.empty=0
		wave(1)
		notice(p,"Two patrols stand between you and "..d[3]..".")
	end)
end
-- Three separate local contracts per settlement. Inventory checks never consume supplies.
X.posts={}
function X.markets()
	local W,Book=require(S.WorldData),require(S.Spellbook)
	local folder=U.folder("VillageRequests",workspace)
	local towns={}
	for _,list in ipairs({W.villages,A.towns}) do
		for _,town in ipairs(list) do table.insert(towns,town) end
	end
	for i,t in ipairs(towns) do
		local ri=G.realmAt(t.pos.X,t.pos.Z)
		local pos=G.at(t.pos+V(0,0,i<=10 and 9 or 19))
		local post=U.part({Name=t.name.." requests",Parent=folder,Position=pos+V(0,2,0),Size=V(3,5,3),Color=stone,Material=M.Slate})
		U.ball(pos+V(0,5.2,0),1.2,{Parent=folder,Color=C(116,247,202),Material=M.Neon,CanCollide=false})
		X.posts[i]=post
		local item=(Config.Shop[t.name] or Config.Shop.common)[1+i%2].id
		local need=i%3+1
		local count=2+i%4
		local dest,best=nil,math.huge
		for j,u in ipairs(towns) do
			local dist=(t.pos-u.pos).Magnitude
			if j~=i and G.realmAt(u.pos.X,u.pos.Z)==ri and dist<best then
				dest,best=j,dist
			end
		end
		-- Hushlight is the only settlement in the Mire.
		dest=dest or 1
		local key="market"..i
		local function finish(p,stats,n)
			stats[key]=n+1
			Ach.bump(p,"quests")
			Progress.addGold(p,35+10*n)
			Progress.addXP(p,L.xpFor(L.inBand(ri,0.2)))
			Magic.give(p,"dust",n+2)
		end
		U.prompt(post,"Village jobs",t.name,0.4,10).Triggered:Connect(function(p)
			if not near(p,post.Position,13) or not A.open(p,ri) then return end
			local st=Magic.state[p]
			local stats=st.stats
			for j,source in ipairs(towns) do
				if stats["letter"..j]==i then
					stats["letter"..j]=0
					stats["market"..j]=4
					Ach.bump(p,"quests")
					Progress.addGold(p,100)
					Magic.give(p,"bigpotion",2)
					notice(p,"Letter delivered from "..source.name..".")
					return
				end
			end
			local n=stats[key] or 1
			if n==1 then
				if (st.inv[item] or 0)<need then
					notice(p,"Show "..need.." × "..Book.Items[item].name.." from the trader. Keep your supplies.")
					return
				end
				finish(p,stats,1)
				stats["hunt"..i]=(stats.kills or 0)+count
				notice(p,"Supplies checked! Defeat "..count.." roaming monsters, then return.")
			elseif n==2 then
				local left=(stats["hunt"..i] or 0)-(stats.kills or 0)
				if left>0 then
					notice(p,"Patrol · "..left.." more monsters to defeat.")
					return
				end
				finish(p,stats,2)
				stats["letter"..i]=dest
				Net.get("Waypoint"):FireClient(p,X.posts[dest].Position,towns[dest].name)
				notice(p,"Deliver a letter to the green post in "..towns[dest].name..".")
			elseif n==3 then
				Net.get("Waypoint"):FireClient(p,X.posts[dest].Position,towns[dest].name)
				notice(p,"Take the letter to "..towns[dest].name..".")
			else
				notice(p,t.name.." · All local jobs complete.")
			end
		end)
	end
end
local elapsed=0
game:GetService("RunService").Heartbeat:Connect(function(dt)
	elapsed=elapsed+dt
	if elapsed<1 then return end
	elapsed=0
	for _,run in pairs(X.runs) do
		run.tick=(run.tick+1)%6
		for j,plate in ipairs(run.traps) do
			local phase=(run.tick+j*(run.plan+1))%6
			plate.Color=phase==1 and C(255,184,45) or phase==2 and C(255,60,48) or stone
			if phase==2 then
				for _,p in ipairs(game:GetService("Players"):GetPlayers()) do
					local root,hum=U.alive(p)
					if root then
						local d=root.Position-plate.Position
						if math.abs(d.X)<plate.Size.X/2 and math.abs(d.Z)<plate.Size.Z/2 and math.abs(d.Y)<5 then
							if run.plan==2 then
								root.AssemblyLinearVelocity=V(0,33,24)
							elseif run.plan==3 then
								root.AssemblyLinearVelocity=V(j==1 and 24 or -24,12,0)
							else
								U.hurt(hum,hum.MaxHealth*(run.plan==0 and 0.08 or 0.12))
							end
						end
					end
				end
			end
		end
		if run.wave>0 then
			local occupied=false
			for _,p in ipairs(game:GetService("Players"):GetPlayers()) do
				if near(p,run.center,80) then
					occupied=true
					break
				end
			end
			run.empty=occupied and 0 or run.empty+1
			if run.empty>=12 then clean(run) end
		end
	end
end)
return X
