Scriptname EHL_Controller extends Quest

; Only EHL_Controller is shipped. The api directory describes live scripts.
;FIELDS
ALE_Logistics host
Actor user
ObjectReference bin
ObjectReference staging
Script_Z_ArcUtilityManager um
Script_Z_ArcItemManager im
Script_Z_ArcScanManager scan
GlobalVariable wilson
Keyword harvesting
Keyword harvested
Keyword harvestable
Keyword animal
Keyword salvaging
Keyword workshopLink
Perk appliances
Perk vehicles
Form battery
bool busy
bool informed
bool failed
bool shortage
int completed
int delivered
int usedCells
int usedTools
int[] paid
int[] cellsPaid
ObjectReference[] sources
ObjectReference master
string previousBodies = "暂无尸体搜集记录"
string previousWorld = "暂无野外拆解记录"
string jobName

Function Snapshot()
;READ
EndFunction

Function RestoreDefaults()
;RESET
    Debug.Notification("地平线后勤设置已重置，下批生效")
EndFunction

Form Function Arc(int id)
    return Game.GetFormFromFile(id, "Z_Architect.esm")
EndFunction

Event OnQuestInit()
    user = Game.GetPlayer()
    RegisterForRemoteEvent(user, "OnPlayerLoadGame")
    Connect()
EndEvent

Event Actor.OnPlayerLoadGame(Actor sender)
    Connect()
EndEvent

Function Connect()
    host = Game.GetFormFromFile(0x805, "AutoLootEyebot.esp") as ALE_Logistics
    bin = Game.GetFormFromFile(0x802, "AutoLootEyebot.esp") as ObjectReference
    staging = Game.GetFormFromFile(0x802, "EyebotHorizon.esp") as ObjectReference
    um = Arc(0x3261) as Script_Z_ArcUtilityManager
    scan = Arc(0x512A) as Script_Z_ArcScanManager
    im = Arc(0x318D) as Script_Z_ArcItemManager
    wilson = Arc(0x2D2A) as GlobalVariable
    battery = Arc(0x2DA8)
    harvesting = Arc(0x4575) as Keyword
    harvested = Arc(0x4574) as Keyword
    harvestable = Arc(0x4573) as Keyword
    animal = Game.GetForm(0x13798) as Keyword
    salvaging = Arc(0x3939) as Keyword
    workshopLink = Game.GetForm(0x54BA6) as Keyword
    appliances = Arc(0x2917) as Perk
    vehicles = Arc(0x366F) as Perk
    FormList tags = Game.GetFormFromFile(0x806, "EyebotHorizon.esp") as FormList
    if !host || !bin || !staging || !um || !im || !scan || !tags || !battery || !wilson
        Problem("主模组或 Horizon 任务绑定失败，无法接收批次")
        return
    endif
    if !um.ItemFlagHarvested || !um.ItemToolkitComp || !um.SM || !um.HarvestList.Length || scan.LootKeywords.Length < 6 || scan.LootList.Length < 6
        Problem("Horizon 回收表或技能管理器缺失")
        return
    endif
    RegisterForCustomEvent(host, "Gathered")
    RegisterForCustomEvent(host, "Collection")
    host.ConfigureCollection(tags, um.ItemFlagHarvested)
    informed = false
    CheckConflict()
EndFunction

Function LogLine(string line)
    if !System:IO:File.AppendLine("EyebotHorizon.log",line)
        Debug.Trace("[EHL] log write failed " + line,2)
    endif
EndFunction

Function Problem(string reason)
    failed = true
    LogLine("ERROR " + reason)
    Debug.Notification("地平线后勤异常：" + reason)
EndFunction

Function CheckConflict()
    if wilson.GetValueInt() == 3
        if !informed && MCM.GetModSettingBool("EyebotHorizon","bWarn:Logistics")
            Debug.Notification("威尔逊区域搜刮已开启，请在威尔逊菜单中手动关闭以避免冲突")
            informed = true
        endif
    else
        informed = false
    endif
EndFunction

Function CheckWilson()
    if wilson.GetValueInt() == 3
        Debug.MessageBox("威尔逊区域搜刮已开启。可在威尔逊菜单手动关闭，后勤扩展不会修改设置。")
    else
        Debug.MessageBox("威尔逊区域自动搜刮未开启。")
    endif
EndFunction

Function ShowBodies()
    Debug.MessageBox(previousBodies)
EndFunction

Function ShowWorld()
    Debug.MessageBox(previousWorld)
EndFunction

; A job owns its settings, charge ledger and staging container until completion.
Function Acquire()
    while busy
        Utility.WaitMenuMode(0.25)
    endwhile
    busy = true
    Snapshot()
    failed = false
    completed = 0
    delivered = 0
    usedTools = 0
    usedCells = 0
    shortage = false
EndFunction

Function AddSource(ObjectReference box)
    if box && sources.Find(box) < 0
        sources = System:Array.Add(sources as Var[],box) as ObjectReference[]
    endif
EndFunction

Function SourcesForBatch(bool field)
    sources = new ObjectReference[5]
    sources[0] = bin
    sources[1] = user
    master = im.GetDestinationMasterContainer()
    if field
        ObjectReference store = im.WorkbenchREF[0]
        if cfgToolStore && store && sources.Find(store) < 0
            sources[2] = store
        endif
        if master
            if cfgToolMaster && sources.Find(master) < 0
                sources[3] = master
            endif
        elseif cfgToolLocal || cfgToolSupply
            WorkshopScript localShop = im.GetLocalWorkshop()
            if localShop
                ObjectReference localBox = localShop.GetContainer()
                if cfgToolLocal && localBox && sources.Find(localBox) < 0
                    sources[4] = localBox
                endif
                if cfgToolSupply && im.GlobalSettingUseSupplyLine.GetValueInt() == 1
                    Location[] linked = localShop.myLocation.GetAllLinkedLocations(im.WorkshopCaravanKeyword)
                    int i = 0
                    while i < linked.Length
                        WorkshopScript shop = im.WorkshopParent.GetWorkshopFromLocation(linked[i])
                        if shop && shop != localShop
                            AddSource(shop.GetContainer())
                        endif
                        i += 1
                    endwhile
                endif
            endif
        endif
    endif
    paid = new int[5]
    while paid.Length < sources.Length
        paid.Add(0)
    endwhile
    cellsPaid = new int[2]
EndFunction

string Function LabelAt(int i)
    if i == 0
        return "眼球机仓库"
    elseif i == 1
        return "背包"
    elseif i == 2
        return "个人储藏室"
    elseif i == 3
        return "主工房"
    elseif i == 4
        return "当地工房"
    endif
    return "补给线 " + (i - 4)
EndFunction

int Function Stock(int i, bool fuel)
    if !sources[i]
        return 0
    endif
    int qty = 0
    if fuel
        if i == 0 && cfgCellBin
            qty = bin.GetItemCount(battery)
        elseif i == 1 && cfgCellPlayer
            qty = user.GetItemCount(battery) - cfgKeepCells
        endif
    elseif (i == 0 && cfgToolBin) || i >= 2
        qty = sources[i].GetComponentCount(um.ItemToolkitComp)
    elseif i == 1 && cfgToolPlayer
        qty = user.GetComponentCount(um.ItemToolkitComp) - cfgKeepTools
    endif
    if qty > 0
        return qty
    endif
    return 0
EndFunction

bool Function Enough(int need, bool fuel)
    int n = sources.Length
    if fuel
        n = 2
    endif
    int i = 0
    while i < n && need > 0
        need -= Stock(i,fuel)
        i += 1
    endwhile
    return need <= 0
EndFunction

bool Function Debit(int need, bool fuel)
    int i = 0
    while need > 0 && i < sources.Length
        int prior = Stock(i,fuel)
        int take = prior
        if take > need
            take = need
        endif
        if take > 0
            if fuel
                sources[i].RemoveItem(battery,take,true)
            else
                sources[i].RemoveComponents(um.ItemToolkitComp,take,true)
            endif
            int delta = prior - Stock(i,fuel)
            if fuel
                cellsPaid[i] += delta
                usedCells += delta
            else
                paid[i] += delta
                usedTools += delta
            endif
            if delta != take
                Problem(LabelAt(i) + " 扣料异常，电池=" + fuel + " 预期=" + take + " 实扣=" + delta)
                return false
            endif
            need -= take
        endif
        i += 1
    endwhile
    if need > 0
        Problem("扣料过程中库存变化，电池=" + fuel + " 缺少=" + need)
        return false
    endif
    return true
EndFunction

bool Function CanPay(int tools, int cells)
    if !Enough(tools,false) || !Enough(cells,true)
        shortage = true
        return false
    endif
    return true
EndFunction

Function InventoryReport()
    if busy
        Debug.Notification("后勤作业进行中，请稍后查看库存")
        return
    endif
    Acquire()
    SourcesForBatch(true)
    string msg = "主工房：未设置"
    if master
        msg = "主工房：" + master.GetDisplayName()
        if master.GetCurrentLocation()
            msg += " " + master.GetCurrentLocation().GetName()
        endif
    endif
    int i = 0
    while i < sources.Length
        if sources[i]
            msg += "\n" + LabelAt(i) + "　工具 " + Stock(i,false)
            if i < 2
                msg += "　电池 " + Stock(i,true)
            endif
        endif
        i += 1
    endwhile
    busy = false
    Debug.MessageBox(msg)
EndFunction

bool Function Valid(ObjectReference target)
    return target && target != user && target != bin && !target.IsDeleted() && !target.IsDisabled() && !target.IsActivationBlocked() && !target.IsQuestItem() && !GardenOfEden.IsCrimeToActivate(target)
EndFunction

Function Hazard(Actor target, Script_Z_ArcUtilityManager:HarvestStruct row, int variant)
    if !cfgHazards || row.ExplosionType <= 0
        return
    endif
    float chance = row.ExplosionChance
    if variant == 2 || variant == 3
        chance += 20.0
    endif
    Form effect = None
    if Utility.RandomFloat(0.0,100.0) <= chance
        if row.ObjType == 1
            effect = um.RandomHazardFromList(um.HarvestExplosionHazards_Robot)
        elseif variant == 3
            effect = um.RandomHazardFromList(um.HarvestExplosionHazards_Glowing)
        else
            effect = um.RandomHazardFromList(um.HarvestExplosionHazards_Diseased)
        endif
    elseif row.ExplosionType == 22 && Utility.RandomFloat(0.0,100.0) <= row.ExplosionChance
        effect = um.RandomHazardFromList(um.HarvestExplosionHazards_Poison)
    endif
    if effect
        um.PlaceObjectOnNPC(target,effect)
    endif
EndFunction

Function Produce(Form item)
    if item
        staging.AddItem(item,1,true)
    endif
EndFunction

Function Deliver(ObjectReference target, int tools, int cells)
    int amount = staging.GetItemCount()
    if amount > 0
        staging.RemoveAllItems(bin,false)
        if staging.GetItemCount() != 0
            Problem("中转未清空，来源 " + target)
            return
        endif
        delivered += amount
    endif
    completed += 1
    if !CanPay(tools,cells)
        Problem("入库期间库存变化，未能结算 " + target)
        return
    endif
    if !Debit(tools,false) || !Debit(cells,true)
        return
    endif
    if cfgVerbose
        LogLine(jobName + " source=" + target + " items=" + amount)
    endif
EndFunction

Function Harvest(Actor target)
    if !target.IsDead() || !target.HasKeyword(harvestable) || target.HasKeyword(harvested) || target.HasKeyword(harvesting) || target.GetItemCount(um.ItemFlagHarvested) > 0
        return
    endif
    Script_Z_ArcUtilityManager:HarvestStruct[] rows = um.HarvestList
    int i = 0
    while i < rows.Length && (!rows[i].Keyword1 || !target.HasKeyword(rows[i].Keyword1))
        i += 1
    endwhile
    if i >= rows.Length
        LogLine("No HarvestList match " + target)
        return
    endif
    Script_Z_ArcUtilityManager:HarvestStruct row = rows[i]
    if row.ObjType == 1
        if !cfgRobot
            return
        endif
    elseif target.HasKeyword(animal)
        if !cfgAnimal
            return
        endif
    elseif !cfgOther
        return
    endif
    if target.HasKeyword(harvesting) || target.GetItemCount(um.ItemFlagHarvested) > 0 || !target.IsDead()
        return
    endif
    target.AddKeyword(harvesting)
    int fee = 0
    if completed % cfgCapacity == 0
        fee = 1
    endif
    if !CanPay(0,fee)
        target.RemoveKeyword(harvesting)
        return
    endif
    int kind = 1
    if row.Keyword2 && target.HasKeyword(row.Keyword2)
        kind = 2
    endif
    if row.Keyword3 && target.HasKeyword(row.Keyword3)
        kind = 3
    endif
    if row.Keyword4 && target.HasKeyword(row.Keyword4)
        kind = 4
    endif
    if row.KeywordAdd && target.HasKeyword(row.KeywordAdd)
        Produce(row.ItemAddLL)
    endif
    int variant = 1
    if row.ItemLL0 && um.GetTorsoDamage(target) >= 50.0
        Produce(row.ItemLL0)
    elseif kind == 2
        variant = 2
        Produce(row.ItemLL2)
    elseif kind == 3
        variant = 3
        Produce(row.ItemLL3)
    elseif kind == 4
        Produce(row.ItemLL4)
    else
        Produce(row.ItemLL1)
    endif
    if kind == 1 && row.ItemHeadLL && um.GetHeadDamage(target) < 5.0
        Produce(row.ItemHeadLL)
    endif
    if kind < 4
        float arms = um.GetArmsDamage(target)
        if row.ItemArmsLL && arms < 50.0
            Produce(row.ItemArmsLL)
        endif
        if row.ItemLegsLL
            float legs = um.GetLegsDamage(target)
            if !row.ItemArmsLL
                legs += arms
            endif
            if legs < 50.0
                Produce(row.ItemLegsLL)
            endif
        endif
    endif
    target.AddItem(um.ItemFlagHarvested,1,true)
    if target.GetItemCount(um.ItemFlagHarvested) < 1
        Problem("写入搜集标记失败 " + target)
        target.RemoveKeyword(harvesting)
        return
    endif
    Hazard(target,row,variant)
    int skill = 4
    if row.ObjType == 1
        skill = 13
    endif
    if cfgXP > 0
        um.SM.AddSkillGain(skill,0.1 * row.SkillMult * cfgXP / 100.0,1000.0,true)
    endif
    Deliver(target,0,fee)
    target.RemoveKeyword(harvesting)
EndFunction

bool Function Category(int i)
    if i == 1
        return cfgMechanical
    elseif i == 2
        return cfgAppliance
    elseif i == 3
        return cfgCold
    elseif i == 4
        return cfgVehicle
    endif
    return cfgFrame
EndFunction

Function Salvage(ObjectReference target, int mode, WorkshopScript home, bool permit)
    if target.HasOwner() || target.GetLinkedRef(workshopLink) || target.IsLocked() || target.HasKeyword(scan.LootKeywords[0])
        return
    endif
    if host.InfrastructureBlocked(target)
        return
    endif
    WorkshopScript place = host.OwnedWorkshop(target.GetCurrentLocation())
    if place && (!permit || (mode >= 10 && place != home))
        return
    endif
    int i = 1
    while i <= 5 && !target.HasKeyword(scan.LootKeywords[i])
        i += 1
    endwhile
    if i > 5 || !Category(i)
        return
    endif
    if (i <= 3 && !user.HasPerk(appliances)) || (i >= 4 && !user.HasPerk(vehicles))
        return
    endif
    if target.HasKeyword(scan.KeywordSalvaged) || target.HasKeyword(salvaging) || target.HasKeyword(scan.KeywordLootWorld)
        return
    endif
    if !scan.LootList[i]
        Problem("野外回收列表缺失 " + i)
        return
    endif
    target.AddKeyword(salvaging)
    if !CanPay(cfgTools,cfgCells)
        target.RemoveKeyword(salvaging)
        return
    endif
    target.AddKeyword(scan.KeywordSalvaged)
    if !target.HasKeyword(scan.KeywordSalvaged)
        Problem("无法标记已回收 " + target)
        target.RemoveKeyword(salvaging)
        return
    endif
    Produce(scan.LootList[i])
    Deliver(target,cfgTools,cfgCells)
    target.RemoveKeyword(salvaging)
EndFunction

Function RunJob(Var[] data, bool bodies)
    int mode = data[1] as int
    if !bodies && mode != 3 && mode != 4 && mode != 10 && mode != 11 && mode != 22 && mode != 23
        return
    endif
    Acquire()
    CheckConflict()
    if (bodies && !cfgBodies) || (!bodies && ((mode < 10 && !cfgAuto) || (mode >= 10 && !cfgManual)))
        busy = false
        return
    endif
    if cfgCapacity < 1 || cfgTools < 0 || cfgCells < 0 || !staging || staging.GetItemCount() != 0
        Problem("配置无效或中转箱仍有未交付物品，停止本批")
        busy = false
        return
    endif
    jobName = "野外拆解"
    if bodies
        jobName = "尸体搜集"
    endif
    SourcesForBatch(!bodies)
    WorkshopScript home = data[2] as WorkshopScript
    bool permit = data[3] as bool
    int i = 4
    while i < data.Length && !shortage && !failed
        ObjectReference target = data[i] as ObjectReference
        if Valid(target)
            if bodies && (target as Actor)
                Harvest(target as Actor)
            elseif !bodies
                Salvage(target,mode,home,permit)
            endif
        endif
        i += 1
    endwhile
    string brief = jobName + " " + completed + "/" + (data.Length - 4) + "，入库 " + delivered + "，工具 " + usedTools + "，电池 " + usedCells
    if failed
        brief += "（异常中止）"
    elseif shortage
        brief += "（耗材不足）"
        if cfgShort
            Debug.Notification(jobName + "耗材不足，剩余目标未处理")
        endif
    endif
    string detail = brief + "\n批次 " + (data[0] as int) + "，未处理 " + (data.Length - 4 - completed)
    i = 0
    while i < sources.Length
        int c = 0
        if i < 2
            c = cellsPaid[i]
        endif
        if c || paid[i]
            detail += "\n" + LabelAt(i) + "　工具 " + paid[i] + "　电池 " + c
        endif
        i += 1
    endwhile
    if bodies
        previousBodies = detail
    else
        previousWorld = detail
    endif
    LogLine(detail)
    if cfgSummary && !failed && (completed > 0 || bodies)
        Debug.Notification(brief)
    endif
    busy = false
EndFunction

Event ALE_Logistics.Collection(ALE_Logistics sender, Var[] args)
    RunJob(args,false)
EndEvent

Event ALE_Logistics.Gathered(ALE_Logistics sender, Var[] args)
    RunJob(args,true)
EndEvent
