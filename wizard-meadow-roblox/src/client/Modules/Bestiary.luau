-- Articulated, local-only geometry. The server owns collision and damage.
local B={}
local V,C,F,R=Vector3.new,Color3.fromRGB,CFrame.new,CFrame.Angles
local M=Enum.Material
local Tween=game:GetService("TweenService")
local Debris=game:GetService("Debris")
local beasts={wolf=true,stalker=true,bog=true}
local swarm={spider=true,junglespider=true,mirebeetle=true,crab=true}
local ivory=C(255,235,177)
local midnight=C(24,21,44)
function B.make(model,folder)
	local n=model:GetAttribute("Signature")
	local species=model:GetAttribute("Species")
	local boss=model:GetAttribute("Elite")
	local fly=model:GetAttribute("Flying")
	local s=model:GetAttribute("BodySize")
	local glow=model:GetAttribute("Aura")
	local hide=model:GetAttribute("HideColor"):Lerp(glow,0.35)
	local dark=hide:Lerp(midnight,0.58)
	local gold=boss and C(255,185,62) or hide:Lerp(ivory,0.32)
	local insect=swarm[species]
	local quad=beasts[species]
	local spirit=fly or species=="slime" or species=="aster"
	local w=math.clamp(s.X*0.57,s.Y*0.32,s.Y*1.5)
	local h=s.Y
	local d=math.clamp(s.Z*0.62,h*0.31,h*1.7)
	local broad=0.82+(n%9)*0.036
	local def={parts={},signature=n,stride=0.78+(n%29)/61,glow=glow,h=h,base=species,flight=spirit,
		form=insect and 1 or quad and 2 or spirit and 3 or 4}
	local built={}
	local function joint(name,x,y,z,side,parent)
		table.insert(def.parts,{name=name,joint=F(x,y,z),side=side or 0,parent=parent})
		built[name]={}
		return name
	end
	local function add(j,x,y,z,a,b,c,col,angle,shape)
		local p=Instance.new(shape=="fin" and "WedgePart" or "Part")
		p.Name=j
		p.Anchored=true
		p.CanCollide=false
		p.CanTouch=false
		p.CanQuery=false
		p.Transparency=1
		p.Material=col==glow and M.Neon or col==gold and M.Metal or M.SmoothPlastic
		if shape=="orb" then p.Shape=Enum.PartType.Ball end
		p.Color=col
		p.Size=V(a,b,c)
		p.CastShadow=b>0.45
		p.Parent=folder
		table.insert(built[j],{part=p,offset=F(x,y,z)*(angle or F())})
	end
	local root=joint("root",0,0,0)
	local low=insect or quad
	local y=low and h*0.48 or h*0.57
	local body=w*broad
	add(root,0,y,0,body,h*(spirit and 0.56 or 0.4),d,hide,nil,(insect or spirit) and "orb" or nil)
	add(root,0,y+0.04*h,d*0.46,body*0.66,h*0.27,d*0.19,dark,R(0,0,0.1*(n%5-2)))
	add(root,0,y,d*0.57,w*0.21,h*0.19,w*0.17,glow,R(0,0,0.78))
	local head=joint("head",0,low and h*0.64 or h*0.81,low and d*0.43 or d*0.08)
	local skull=w*(0.46+n%6*0.04)
	add(head,0,0,0,skull,h*0.29,d*0.56,dark,nil,spirit and "orb" or nil)
	if quad then
		add(head,0,-h*0.05,d*0.32,skull*0.71,h*0.16,d*0.28,hide)
		local jaw=joint("jaw",0,-h*0.12,d*0.18,0,head)
		add(jaw,0,-0.02*h,0.12*d,skull*0.64,0.08*h,0.31*d,ivory)
	elseif species=="shroomling" then
		add(head,0,h*0.1,0,w*1.65,h*0.32,d*1.6,hide,nil,"orb")
		add(head,0,h*0.08,0,w*1.48,h*0.06,d*1.48,glow,nil,"orb")
	end
	local eyes=n%3+1
	for i=1,eyes do
		add(head,(i-(eyes+1)/2)*skull*0.28,0.02*h,d*0.28,skull*(eyes==1 and 0.4 or 0.18),h*0.06,d*0.07,glow,R(0,0,(i-(eyes+1)/2)*0.31))
	end
	for _,k in ipairs({-1,1}) do
		local horn=h*(0.12+n%7*0.022)
		add(head,k*skull*0.39,h*0.13,0,w*0.12,horn,d*0.16,gold,R(0,0,k*(n%5-2)*0.43),"fin")
		if low then
			local pairsN=insect and (species=="crab" and 3 or 4) or 2
			for i=1,pairsN do
				local j=joint("legs"..((k<0 and 0 or pairsN)+i),k*w*0.35,h*0.41,d*(i-(pairsN+1)/2)*0.68/(pairsN-1),k)
				local span=insect and 0.34 or 0.1
				add(j,k*w*span/2,-h*0.07,0,w*(span+0.16),h*0.16,d*0.14,hide,R(0,0,k*0.18))
				add(j,k*w*span,-h*0.24,0,w*0.14,h*0.36,d*0.13,dark,R(0,0,k*0.22),"fin")
			end
			local claw=joint("arm"..(k+2),k*w*0.34,y,d*0.46,k)
			add(claw,k*w*0.09,0,d*0.15,w*0.15,h*0.22,d*0.4,ivory,R(0,k*0.4,0),"fin")
		elseif spirit then
			local wing=joint(k<0 and "W1" or "W3",k*w*0.35,y,0,k)
			for j=1,3+n%3 do
				add(wing,k*w*j*0.16,h*0.035*j,-d*0.07*j,w*0.22,h*(0.58-j*0.065),d*0.2,j==1 and glow or j%2==0 and gold or hide,R(0,k*0.3,-k*0.48),"fin")
			end
		else
			local leg=joint(k<0 and "legL" or "legR",k*body*0.25,h*0.41,0,k)
			add(leg,0,-h*0.18,0,w*0.28,h*0.39,d*0.6,dark)
			add(leg,0,-h*0.34,d*0.12,w*0.36,h*0.13,d*0.84,hide)
			local arm=joint(k<0 and "armL" or "armR",k*body*0.61,h*0.69,0,k)
			add(arm,0,-h*0.19,0,w*0.31,h*0.44,d*0.57,dark)
			add(arm,0,0,0,w*0.48,h*0.21,d*0.84,gold,R(0,0,-k*0.25),"fin")
			add(arm,0,-h*0.36,0,w*0.38,h*0.19,d*0.71,hide)
			if k==1 then
				add(arm,0,-h*0.34,d*0.44,w*0.1,h*0.82,w*0.1,gold)
				add(arm,0,h*0.11,d*0.44,w*(0.17+n%4*0.1),h*(0.22+n%5*0.04),w*0.18,glow,R(0,0,0.18),n%2==0 and "fin" or "orb")
			end
		end
	end
	if low or spirit then
		local parent=root
		for i=1,3+n%4 do
			local j=joint("segs"..i,0,i==1 and y or 0,i==1 and -d*0.4 or -d*0.14,0,parent)
			add(j,0,0,-d*0.07,w*(0.35-i*0.036),h*(0.26-i*0.024),d*0.19,i==3+n%4 and glow or dark)
			parent=j
		end
	end
	if boss or spirit then
		local halo=joint("halo",0,h*1.08,0)
		local count=4+n%6
		for i=1,count do
			local a=i*math.pi*2/count
			add(halo,w*0.69*math.cos(a),0,w*0.69*math.sin(a),w*0.12,h*(0.1+i%2*0.09),w*0.12,i%2==0 and glow or gold,R(0,-a,0.5),"fin")
		end
	end
	return def,built
end

function B.motion(def,t,ph,mv,st)
	local n=def.signature
	local pulse=math.sin(t*(1.5+n%11*0.18))
	local hit=st.act and math.sin(st.k*math.pi) or 0
	local stride=math.sin(ph)*mv
	local flourish=math.sin(st.k*math.pi)*(0.06+((n*37)%101)*0.002)
	local y=def.flight and pulse*0.063 or math.abs(stride)*0.035
	local twist=math.sin(ph*0.5)*mv*(0.04+n%7*0.018)
	local force=hit*(0.19+n%8*0.028)
	if def.form==1 then twist=twist+stride*0.13 end
	if def.form==2 then y=y+math.abs(stride)*0.06 end
	if def.form==3 then twist=twist+0.18*pulse end
	local attack=n%4
	return F(0,def.h*(y-0.07*st.wind+(attack==0 and force*0.4 or 0)),force*def.h*0.45)
		*R(attack==1 and -force or stride*0.05,twist+flourish+(attack==2 and force*2 or 0),pulse*0.04+(attack==3 and force or 0))
end

function B.flash(r,low)
	local d=r.def.signature and r.def or r.fx
	if not d then return end
	local n=d.signature
	local cf=r.root.CFrame
	local count=low and 4 or 9
	local special=r.act=="special" or r.act=="slam"
	local reach=math.clamp(d.h,3,12)*(special and 1.4 or 0.92)
	for i=1,count do
		local a=(special and 6.28 or 2.7)*(i/count-0.5)
		local frame=cf*R(0,0,special and 0 or (n%9-4)*0.26)*R(0,a,0)
		local p=Instance.new("Part")
		p.Anchored=true
		p.CanCollide=false
		p.CanTouch=false
		p.CanQuery=false
		p.CastShadow=false
		p.Material=M.Neon
		p.Color=i%3==0 and ivory or d.glow
		p.Size=V(reach/count,0.15,0.32)
		p.CFrame=frame*F(0,0,-0.32*reach)
		p.Parent=workspace
		Tween:Create(p,TweenInfo.new(0.32,Enum.EasingStyle.Quad,Enum.EasingDirection.Out),{
			CFrame=frame*F(0,special and math.sin(a*3)*reach*0.28 or 0,-reach),
			Size=V(reach*(special and 6.4 or 2.8)/count,0.05,0.08),Transparency=1}):Play()
		Debris:AddItem(p,0.4)
	end
end
return B
