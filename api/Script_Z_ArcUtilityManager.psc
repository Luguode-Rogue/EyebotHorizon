Scriptname Script_Z_ArcUtilityManager extends Quest
; Compile-time declarations for the installed Horizon VM, never ship these stubs.
Struct HarvestStruct
Keyword Keyword1
Form ItemLL1
Keyword Keyword2
Form ItemLL2
Keyword Keyword3
Form ItemLL3
Keyword Keyword4
Form ItemLL4
Keyword KeywordAdd
Form ItemAddLL
Form ItemLL0
Form ItemHeadLL
Form ItemLegsLL
Form ItemArmsLL
float SkillMult
float ObjSize
int ObjType
int ExplosionType
float ExplosionChance
EndStruct
HarvestStruct[] Property HarvestList Auto
Component Property ItemToolkitComp Auto
Form Property ItemFlagHarvested Auto
Script_Z_SkillManager Property SM Auto
Script_Z_ArcItemManager Property IM Auto
Form[] Property HarvestExplosionHazards_Robot Auto
Form[] Property HarvestExplosionHazards_Glowing Auto
Form[] Property HarvestExplosionHazards_Diseased Auto
Form[] Property HarvestExplosionHazards_Poison Auto
Form[] Property HarvestExplosionHazards_Salvage Auto
float Function GetTorsoDamage(ObjectReference target) native
float Function GetHeadDamage(ObjectReference target) native
float Function GetLegsDamage(ObjectReference target) native
float Function GetArmsDamage(ObjectReference target) native
Form Function RandomHazardFromList(Form[] pool) native
Function PlaceObjectOnNPC(ObjectReference target, Form obj) native
