-- School controls the stroke. Each page changes the rhythm, path and imprint.
local Book=require(game:GetService("ReplicatedStorage").Shared:WaitForChild("Spellbook"))
local Tween=game:GetService("TweenService")
local Debris=game:GetService("Debris")
local V,F,R=Vector3.new,CFrame.new,CFrame.Angles
local sin,cos,pi=math.sin,math.cos,math.pi
local Arts={}
local pages,counts={},{}
for i,s in ipairs(Book.Spells) do
	counts[s.school]=(counts[s.school] or 0)+1
	pages[i]=counts[s.school]
end
function Arts.rate(i)
	return math.max(1.78+pages[i]*0.07,math.min(3.6,1.1/Book.Spells[i].cooldown))
end
function Arts.pose(i,u)
	local s=Book.Spells[i].school
	local n=pages[i]
	local t=u*pi
	local a=sin(t)
	local b=t*(1.5+n*0.085)
	local x,y=cos(b),sin(b)
	if s=="fire" then x,y=-sin(b),-cos(2*t)
	elseif s=="frost" then x,y=cos(b*1.6),sin(b)*0.5
	elseif s=="storm" then x,y=sin(3*b),cos(b)
	elseif s=="nature" then x,y=sin(2*b)*0.7,-cos(b)
	elseif s=="poison" then x,y=cos(b)*u,sin(2*b)
	elseif s=="earth" then x,y=-a*0.5,math.clamp(3*cos(t),-1,1)
	elseif s=="wind" then x,y=sin(b*1.5),cos(b*1.5)
	elseif s=="shadow" then x,y=-cos(b)*(1-u),-sin(b)
	elseif s=="light" then x,y=-a,1-math.abs(2*u-1)
	end
	local side=n%2==0 and 1 or -1
	return x*a*side*(0.07+n*0.009),y*a*0.13,-a*(0.02+n*0.009),
		y*a*0.21,x*a*0.19*side,a*(x*0.33+side*0.021*n)
end

-- Radiating petals, spirals, crowns and collapsing constellations.
local function path(s,n,j,count,t)
	local angle=2*pi*j/count+n*0.51
	local spoke=j%2==0 and 1 or 0.64
	local r=t*spoke
	local h=sin(t*pi)*0.27
	if n==2 then angle=angle+t*1.7
	elseif n==3 then r=t*(0.7+0.3*cos(angle*3))
	elseif n==4 then h=h+sin(angle*2)*t*0.6
	elseif n==5 then angle=angle+spoke*t*3
	elseif n==6 then r=1-t*0.87
	elseif n==7 then h=h+t*(spoke-0.8)*4
	elseif n==8 then angle=angle+sin(t*pi)*1.4
	elseif n==9 then r=math.abs(1-2*t)*spoke
	elseif n==10 then angle=angle+t*3*(j%2==0 and 1 or -1)
	end
	if s=="fire" then h=h+t*t*spoke
	elseif s=="frost" then h=h+t*0.45
	elseif s=="storm" then angle=angle+sin(t*11+j)*0.28
	elseif s=="nature" then h=h+sin(pi*t)*spoke*0.7
	elseif s=="poison" then h=h+t*(0.4+j%3*0.3)
	elseif s=="earth" then h=h*2.6-t*0.18
	elseif s=="wind" then angle=angle+t*2.2
	elseif s=="arcane" then h=h+cos(angle*2)*r*0.65
	elseif s=="shadow" then r=1.1-r
	elseif s=="light" then h=h+spoke*t*1.25 end
	local theta=angle%(2*pi)
	return V(r*cos(theta),h,r*sin(theta))
end
Arts.path=path
local active=0
function Arts.impact(pos,i,low,part)
	local spell=Book.Spells[i]
	if not spell or active>=(low and 3 or 7) then return end
	active=active+1
	task.delay(0.8,function() active=active-1 end)
	local s,n=spell.school,pages[i]
	local count=(low and 4 or 8)+n%4
	local radius=math.clamp(spell.radius*0.52+spell.tier*0.38,3,10)
	local tint=spell.color
	local hot=tint:Lerp(Color3.new(1,1,1),0.66)
	local time=0.34+0.025*n
	local size=radius*0.055
	local orb=s=="poison" or s=="shadow" or s=="fire"
	local length=(s=="frost" or s=="light") and 0.48 or 0.27
	for j=1,count do
		local a=pos+path(s,n,j,count,0)*radius
		local b=pos+path(s,n,j,count,0.52)*radius
		local c=pos+path(s,n,j,count,1)*radius
		local body=part({Name="SpellTrace",Material=Enum.Material.Neon,Color=hot,Transparency=0.16,
			Shape=orb and Enum.PartType.Ball or Enum.PartType.Block,
			Size=V(size,size,size),CFrame=F(a)})
		local function aim(from,to)
			if (from-to).Magnitude<0.001 then return F(from) end
			return CFrame.lookAt(from,to)*R(0,0,j)
		end
		local span=V(size*(s=="earth" and 3 or 1.6),size,radius*length)
		Tween:Create(body,TweenInfo.new(time*0.44,Enum.EasingStyle.Quad,Enum.EasingDirection.Out),
			{CFrame=aim(b,c),Size=span,Color=j%3==0 and hot or tint}):Play()
		task.delay(time*0.44,function()
			if body.Parent then
				Tween:Create(body,TweenInfo.new(time*0.56,Enum.EasingStyle.Quad,Enum.EasingDirection.Out),
					{CFrame=aim(c,b),Transparency=1,Size=V(0.05,0.05,size)}):Play()
			end
		end)
		Debris:AddItem(body,time+0.09)
		if not low and j%2==0 then
			local echo=part({Name="Afterglow",Material=Enum.Material.Neon,Color=tint,Size=V(size,0.09,size),
				CFrame=F(pos)*R(0,j*2*pi/count,0),Transparency=0.32})
			Tween:Create(echo,TweenInfo.new(time*0.72),{CFrame=F(pos)*R(0,j*2*pi/count+n*0.23,0)*F(0,0,-radius*0.62),
				Size=V(radius*0.8,0.05,0.08),Transparency=1}):Play()
			Debris:AddItem(echo,time)
		end
	end
end
return Arts
