"""Generate the extension menu, batch snapshot and defaults from one schema."""
from pathlib import Path
import json
name='EyebotHorizon'
stage=Path('build/package')
out=stage/'MCM'/'Config'/name
out.mkdir(parents=True,exist_ok=True)
pages=[]
settings=[]
fields=[]
load=[]
reset=[]
def page(title):
    global content
    content=[]
    pages.append(dict(pageDisplayName=title,content=content))
def section(t):
    content.append(dict(type='section',text=t))
def opt(k,t,v=True,limit=None,helptext=''):
    toggle=limit is None
    ty='Bool' if toggle else 'Float'
    key=('b' if toggle else 'f')+k
    ident=key+':Logistics'
    options=dict(sourceType='ModSetting'+ty)
    if not toggle:
        options.update(min=limit[0],max=limit[1],step=1)
    content.append(dict(type='switcher' if toggle else 'slider',text=t,id=ident,help=helptext,valueOptions=options))
    settings.append(key+'='+str(int(v)))
    fields.append(('bool ' if toggle else 'int ')+'cfg'+k)
    args=f'"{name}", "{ident}"'
    load.append(f'    cfg{k} = MCM.GetModSetting{ty}({args})'+('' if toggle else ' as int'))
    reset.append(f'    MCM.SetModSetting{ty}({args}, {str(v).lower()})')
def button(fn,t):
    content.append(dict(type='button',text=t,action=dict(type='CallFunction',form=name+'.esp|805',function=fn)))
page('功能管理')
section('独立作业开关')
opt('Bodies','搬运后自动搜集尸体')
opt('Auto','自动搜刮时拆解')
opt('Manual','全部收集和常规收集时拆解')
section('参数从下一批作业起生效')
page('尸体搜集')
opt('Robot','机器人')
opt('Animal','动物')
opt('Other','其他可搜集生物')
opt('Capacity','每节工程电池可搜集数量',5,(1,100),'按本批成功数量向上取整，余电不跨批。')
opt('Hazards','保留搜集危险事件',True,None,'搬运后的尸体附近可能连续发生爆炸或其他危险。')
opt('XP','技能经验倍率（%）',100,(0,500))
page('野外拆解')
for k,t in zip(['Mechanical','Appliance','Cold','Vehicle','Frame'],['机械','电器','制冷设备','车辆','损毁动力甲骨架']):
    opt(k,t)
section('每个目标的费用')
opt('Tools','常用工具组件',1,(0,20))
opt('Cells','工程电池',1,(0,20))
page('耗材管理')
section('常用工具 · 按顺序取用')
for k,t in zip(['Bin','Player','Store','Master','Local','Supply'],['眼球机仓库','玩家背包','个人储藏室','主工房','当地工房（未设主工房时）','补给线（未设主工房时）']):
    opt('Tool'+k,t)
opt('KeepTools','背包最低保留工具组件',0,(0,100))
section('工程电池')
opt('CellBin','眼球机仓库')
opt('CellPlayer','玩家背包')
opt('KeepCells','背包最低保留电池',0,(0,100))
button('InventoryReport','查看主工房与各来源可用量')
page('作业记录')
opt('Summary','作业完成摘要')
opt('Short','缺料提示')
opt('Warn','威尔逊区域搜刮冲突提示')
button('ShowBodies','上次尸体搜集与消耗')
button('ShowWorld','上次野外拆解与消耗')
button('CheckWilson','查看威尔逊区域搜刮状态')
page('高级设置')
opt('Verbose','记录详细作业日志',False)
button('RestoreDefaults','恢复扩展默认设置')
cfg=dict(minMcmVersion=4,modName=name,displayName='眼球机 · 地平线后勤',pluginRequirements=[name+'.esp'],pages=pages)
(out/'config.json').write_text(json.dumps(cfg,ensure_ascii=False,indent=2),encoding='utf8')
(out/'settings.ini').write_text('[Logistics]\n'+'\n'.join(settings)+'\n',encoding='ascii')
(stage/'meta.ini').write_text('[General]\ngameName=Fallout4\nversion=1.0.0\nmodid=0\n',encoding='ascii')
script=Path('EHL_Controller.psc').read_text('utf8').replace(';FIELDS','\n'.join(fields)).replace(';READ','\n'.join(load)).replace(';RESET','\n'.join(reset))
Path('build/source/EHL_Controller.psc').write_text(script,encoding='utf8')
